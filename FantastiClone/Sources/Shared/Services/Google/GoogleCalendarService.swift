import Foundation
import SwiftUI

/// Direct Google Calendar integration: signs in with OAuth, lists the account's
/// calendars, and reads/writes their events — the way Fantastical connects a
/// Google account without relying on the OS calendar database.
@MainActor
@Observable
final class GoogleCalendarService {
    private let authenticator = GoogleAuthenticator()

    private(set) var calendars: [CalendarInfo] = []
    private(set) var accountEmail: String?
    private(set) var lastError: String?
    /// Changes whenever sign-in state or the calendar list changes, so the
    /// agenda knows to reload.
    private(set) var stateToken = 0

    private var calendarColorsByID: [String: Color] = [:]

    var isConfigured: Bool { GoogleConfig.isConfigured }
    var isSignedIn: Bool { accountEmail != nil }

    func isGoogleCalendar(_ id: String?) -> Bool {
        guard let id else { return false }
        return calendarColorsByID.keys.contains(id)
    }

    func dismissError() {
        lastError = nil
    }

    // MARK: - Session lifecycle

    /// Restores a prior session on launch if a refresh token is stored.
    func restore() async {
        guard isConfigured, authenticator.hasStoredSession else { return }
        await loadAccount()
    }

    func signIn() async {
        do {
            try await authenticator.signIn()
            await loadAccount()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func signOut() {
        authenticator.signOut()
        calendars = []
        calendarColorsByID = [:]
        accountEmail = nil
        stateToken += 1
    }

    private func loadAccount() async {
        do {
            let token = try await authenticator.validAccessToken()
            accountEmail = try await fetchEmail(token: token)
            try await reloadCalendars(token: token)
            stateToken += 1
        } catch {
            lastError = error.localizedDescription
        }
    }

    // MARK: - Calendars

    private func reloadCalendars(token: String) async throws {
        let url = GoogleConfig.apiBase.appending(path: "users/me/calendarList")
        let list: GoogleAPI.CalendarList = try await get(url: url, token: token)
        let entries = list.items ?? []
        calendars = entries.map { entry in
            let color = Color(hex: entry.backgroundColor) ?? .fantastical
            calendarColorsByID[entry.id] = color
            let writable = entry.accessRole == "owner" || entry.accessRole == "writer"
            return CalendarInfo(
                id: entry.id,
                kind: .events,
                title: entry.summary ?? entry.id,
                color: color,
                sourceName: "Google",
                allowsModifications: writable,
                isSubscribed: entry.primary != true
            )
        }
    }

    private func fetchEmail(token: String) async throws -> String? {
        let info: GoogleAPI.UserInfo = try await get(url: GoogleConfig.userInfoEndpoint, token: token)
        return info.email
    }

    // MARK: - Events

    func events(in interval: DateInterval, calendarIDs: Set<String>?) async -> [CalendarItem] {
        guard isSignedIn else { return [] }
        let visible = calendars.filter { calendar in
            calendarIDs?.contains(calendar.id) ?? true
        }
        guard !visible.isEmpty else { return [] }
        do {
            let token = try await authenticator.validAccessToken()
            var results: [CalendarItem] = []
            for calendar in visible {
                results += try await fetchEvents(
                    calendarID: calendar.id, token: token, interval: interval
                )
            }
            return results
        } catch {
            lastError = error.localizedDescription
            return []
        }
    }

    private func fetchEvents(
        calendarID: String, token: String, interval: DateInterval
    ) async throws -> [CalendarItem] {
        var components = URLComponents(
            url: GoogleConfig.apiBase.appending(path: "calendars/\(calendarID)/events"),
            resolvingAgainstBaseURL: false
        )!
        components.queryItems = [
            URLQueryItem(name: "timeMin", value: GoogleDateFormat.rfc3339(interval.start)),
            URLQueryItem(name: "timeMax", value: GoogleDateFormat.rfc3339(interval.end)),
            URLQueryItem(name: "singleEvents", value: "true"),
            URLQueryItem(name: "orderBy", value: "startTime"),
            URLQueryItem(name: "maxResults", value: "2500"),
        ]
        let list: GoogleAPI.EventList = try await get(url: components.url!, token: token)
        let color = calendarColorsByID[calendarID] ?? .fantastical
        return (list.items ?? [])
            .filter { $0.status != "cancelled" }
            .compactMap { CalendarItem(googleEvent: $0, calendarID: calendarID, color: color) }
    }

    // MARK: - Mutations

    func create(draft: EventDraft) async throws {
        guard let calendarID = draft.calendarID else { throw GoogleError.api("No calendar selected") }
        let token = try await authenticator.validAccessToken()
        let url = GoogleConfig.apiBase.appending(path: "calendars/\(calendarID)/events")
        try await send(method: "POST", url: url, token: token, body: GoogleEventBody.json(from: draft))
        stateToken += 1
    }

    func update(eventID: String, draft: EventDraft) async throws {
        guard let calendarID = draft.calendarID else { throw GoogleError.api("No calendar selected") }
        let token = try await authenticator.validAccessToken()
        let url = GoogleConfig.apiBase.appending(path: "calendars/\(calendarID)/events/\(eventID)")
        try await send(method: "PATCH", url: url, token: token, body: GoogleEventBody.json(from: draft))
        stateToken += 1
    }

    func delete(calendarID: String, eventID: String) async throws {
        let token = try await authenticator.validAccessToken()
        let url = GoogleConfig.apiBase.appending(path: "calendars/\(calendarID)/events/\(eventID)")
        try await send(method: "DELETE", url: url, token: token, body: nil)
        stateToken += 1
    }

    // MARK: - Networking

    private func get<T: Decodable>(url: URL, token: String) async throws -> T {
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        try Self.validate(response, data: data)
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func send(method: String, url: URL, token: String, body: Data?) async throws {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        try Self.validate(response, data: data)
    }

    private static func validate(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else { return }
        guard (200...299).contains(http.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
            throw GoogleError.api(message)
        }
    }
}
