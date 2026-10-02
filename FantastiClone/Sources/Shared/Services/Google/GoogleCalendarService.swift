import Foundation
import SwiftUI

/// A connected Google account. Refresh tokens live in the Keychain (keyed by
/// `id`); the email is cached here so accounts can be listed before any network
/// call completes.
struct GoogleAccount: Identifiable, Hashable, Codable {
    let id: UUID
    var email: String?
}

/// Direct Google Calendar integration: signs in one or more Google accounts with
/// OAuth, lists each account's calendars, and reads/writes their events — the way
/// Fantastical connects Google accounts without relying on the OS calendar database.
///
/// Calendar IDs are not unique across accounts (e.g. two accounts both see the
/// same holiday calendar), so every calendar and event is exposed with a
/// *composite* ID of the form `accountUUID␟rawCalendarID`. That keeps IDs globally
/// unique for calendar sets and visibility, and lets mutations route back to the
/// account that owns them.
@MainActor
@Observable
final class GoogleCalendarService {
    private static let separator = "\u{1F}"
    private static let accountsKey = "google.accounts"
    private static let legacyRefreshTokenKey = "refreshToken"

    private(set) var accounts: [GoogleAccount] = []
    private(set) var lastError: String?
    /// Changes whenever the set of accounts or their calendars changes, so the
    /// agenda knows to reload.
    private(set) var stateToken = 0

    private var authenticators: [UUID: GoogleAuthenticator] = [:]
    private var calendarsByAccount: [UUID: [CalendarInfo]] = [:]
    private var colorsByCompositeID: [String: Color] = [:]

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isConfigured: Bool { GoogleConfig.isConfigured }
    var isSignedIn: Bool { !accounts.isEmpty }

    /// Every Google calendar across all accounts, each with a composite ID.
    var calendars: [CalendarInfo] {
        accounts.flatMap { calendarsByAccount[$0.id] ?? [] }
    }

    /// The calendars belonging to a single account (for grouped display).
    func calendars(for accountID: UUID) -> [CalendarInfo] {
        calendarsByAccount[accountID] ?? []
    }

    func isGoogleCalendar(_ id: String?) -> Bool {
        guard let id else { return false }
        return colorsByCompositeID.keys.contains(id)
    }

    func dismissError() {
        lastError = nil
    }

    // MARK: - Session lifecycle

    /// Restores previously connected accounts on launch.
    func restore() async {
        guard isConfigured else { return }
        migrateLegacyAccountIfNeeded()
        accounts = loadAccounts()
        for account in accounts {
            await loadAccount(account.id)
        }
        stateToken += 1
    }

    /// Runs the interactive OAuth flow and adds the resulting account.
    func addAccount() async {
        guard isConfigured else {
            lastError = GoogleError.notConfigured.localizedDescription
            return
        }
        let id = UUID()
        let auth = authenticator(for: id)
        do {
            try await auth.signIn()
            let token = try await auth.validAccessToken()
            let email = try await fetchEmail(token: token)
            // Re-authenticating an already-connected account replaces it rather
            // than creating a duplicate.
            if let email {
                for existing in accounts where existing.email == email {
                    removeAccountData(existing.id)
                }
                accounts.removeAll { $0.email == email }
            }
            calendarsByAccount[id] = try await fetchCalendars(accountID: id, email: email, token: token)
            accounts.append(GoogleAccount(id: id, email: email))
            saveAccounts()
            stateToken += 1
        } catch {
            // Roll back the half-created account so a failed attempt leaves no trace.
            removeAccountData(id)
            lastError = error.localizedDescription
        }
    }

    /// Signs out a single account, forgetting its token and calendars.
    func signOut(accountID: UUID) {
        removeAccountData(accountID)
        accounts.removeAll { $0.id == accountID }
        saveAccounts()
        stateToken += 1
    }

    /// Signs out every connected account.
    func signOutAll() {
        for account in accounts { removeAccountData(account.id) }
        accounts = []
        saveAccounts()
        stateToken += 1
    }

    private func loadAccount(_ id: UUID) async {
        do {
            let token = try await authenticator(for: id).validAccessToken()
            let email = try await fetchEmail(token: token)
            if let index = accounts.firstIndex(where: { $0.id == id }) {
                accounts[index].email = email ?? accounts[index].email
            }
            calendarsByAccount[id] = try await fetchCalendars(
                accountID: id, email: email ?? accounts.first { $0.id == id }?.email, token: token
            )
            saveAccounts()
        } catch {
            lastError = error.localizedDescription
        }
    }

    private func authenticator(for id: UUID) -> GoogleAuthenticator {
        if let existing = authenticators[id] { return existing }
        let authenticator = GoogleAuthenticator(refreshTokenKey: "refreshToken.\(id.uuidString)")
        authenticators[id] = authenticator
        return authenticator
    }

    /// Clears all in-memory and Keychain state for an account (but not the
    /// `accounts` list — callers decide whether to keep the record).
    private func removeAccountData(_ id: UUID) {
        authenticator(for: id).signOut()
        authenticators[id] = nil
        calendarsByAccount[id] = nil
        colorsByCompositeID = colorsByCompositeID.filter { Self.accountID(from: $0.key) != id }
    }

    // MARK: - Calendars

    private func fetchCalendars(
        accountID: UUID, email: String?, token: String
    ) async throws -> [CalendarInfo] {
        let url = GoogleConfig.apiBase.appending(path: "users/me/calendarList")
        let list: GoogleAPI.CalendarList = try await get(url: url, token: token)
        return (list.items ?? []).map { entry in
            let color = Color(hex: entry.backgroundColor) ?? .fantastical
            let composite = Self.compositeID(account: accountID, rawID: entry.id)
            colorsByCompositeID[composite] = color
            let writable = entry.accessRole == "owner" || entry.accessRole == "writer"
            return CalendarInfo(
                id: composite,
                kind: .events,
                title: entry.summary ?? entry.id,
                color: color,
                sourceName: email ?? "Google",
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
        var results: [CalendarItem] = []
        for account in accounts {
            let visible = (calendarsByAccount[account.id] ?? []).filter { calendar in
                calendarIDs?.contains(calendar.id) ?? true
            }
            guard !visible.isEmpty else { continue }
            do {
                let token = try await authenticator(for: account.id).validAccessToken()
                for calendar in visible {
                    results += try await fetchEvents(
                        compositeID: calendar.id, token: token, interval: interval
                    )
                }
            } catch {
                lastError = error.localizedDescription
            }
        }
        return results
    }

    private func fetchEvents(
        compositeID: String, token: String, interval: DateInterval
    ) async throws -> [CalendarItem] {
        let calendarID = Self.rawCalendarID(compositeID)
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
        let color = colorsByCompositeID[compositeID] ?? .fantastical
        return (list.items ?? [])
            .filter { $0.status != "cancelled" }
            .compactMap { CalendarItem(googleEvent: $0, calendarID: compositeID, color: color) }
    }

    // MARK: - Mutations

    func create(draft: EventDraft) async throws -> String {
        let (accountID, calendarID) = try resolve(draft.calendarID)
        let token = try await authenticator(for: accountID).validAccessToken()
        let url = GoogleConfig.apiBase.appending(path: "calendars/\(calendarID)/events")
        let data = try await send(method: "POST", url: url, token: token, body: GoogleEventBody.json(from: draft))
        guard let eventID = try JSONDecoder().decode(GoogleAPI.Event.self, from: data).id else {
            throw GoogleError.api("Google did not return an event ID")
        }
        stateToken += 1
        return eventID
    }

    func update(eventID: String, draft: EventDraft) async throws {
        let (accountID, calendarID) = try resolve(draft.calendarID)
        let token = try await authenticator(for: accountID).validAccessToken()
        let url = GoogleConfig.apiBase.appending(path: "calendars/\(calendarID)/events/\(eventID)")
        _ = try await send(method: "PATCH", url: url, token: token, body: GoogleEventBody.json(from: draft))
        stateToken += 1
    }

    func delete(calendarID compositeID: String, eventID: String) async throws {
        let (accountID, calendarID) = try resolve(compositeID)
        let token = try await authenticator(for: accountID).validAccessToken()
        let url = GoogleConfig.apiBase.appending(path: "calendars/\(calendarID)/events/\(eventID)")
        _ = try await send(method: "DELETE", url: url, token: token, body: nil)
        stateToken += 1
    }

    /// Ends a Google recurring series immediately before an expanded occurrence.
    /// This preserves earlier occurrences while removing the selected one and every following one.
    func deleteFutureInstances(
        calendarID compositeID: String,
        occurrenceID: String,
        seriesID: String?,
        firstFutureStart: Date,
        isAllDay: Bool
    ) async throws {
        guard let seriesID else {
            try await delete(calendarID: compositeID, eventID: occurrenceID)
            return
        }
        let (accountID, calendarID) = try resolve(compositeID)
        let token = try await authenticator(for: accountID).validAccessToken()
        let seriesURL = GoogleConfig.apiBase.appending(path: "calendars/\(calendarID)/events/\(seriesID)")
        let series: GoogleAPI.Event = try await get(url: seriesURL, token: token)
        guard let recurrence = series.recurrence else {
            try await delete(calendarID: compositeID, eventID: occurrenceID)
            return
        }

        let truncated = Self.recurrence(recurrence, endingBefore: GoogleDateFormat.recurrenceEnd(
            before: firstFutureStart, isAllDay: isAllDay
        ))
        let body = try JSONSerialization.data(withJSONObject: ["recurrence": truncated])
        _ = try await send(method: "PATCH", url: seriesURL, token: token, body: body)
        stateToken += 1
    }

    private static func recurrence(_ rules: [String], endingBefore end: String) -> [String] {
        rules.map { rule in
            guard rule.uppercased().hasPrefix("RRULE:") else { return rule }
            let components = rule.split(separator: ";").filter { component in
                let uppercased = component.uppercased()
                return !uppercased.hasPrefix("UNTIL=") && !uppercased.hasPrefix("COUNT=")
            }.map(String.init)
            return (components + ["UNTIL=\(end)"]).joined(separator: ";")
        }
    }

    /// Splits a composite calendar ID into its owning account and raw calendar ID.
    private func resolve(_ compositeID: String?) throws -> (accountID: UUID, calendarID: String) {
        guard let compositeID, let accountID = Self.accountID(from: compositeID) else {
            throw GoogleError.api("No calendar selected")
        }
        return (accountID, Self.rawCalendarID(compositeID))
    }

    // MARK: - Composite calendar IDs

    static func compositeID(account: UUID, rawID: String) -> String {
        "\(account.uuidString)\(separator)\(rawID)"
    }

    static func accountID(from compositeID: String) -> UUID? {
        guard let range = compositeID.range(of: separator) else { return nil }
        return UUID(uuidString: String(compositeID[..<range.lowerBound]))
    }

    static func rawCalendarID(_ compositeID: String) -> String {
        guard let range = compositeID.range(of: separator) else { return compositeID }
        return String(compositeID[range.upperBound...])
    }

    // MARK: - Account persistence

    private func loadAccounts() -> [GoogleAccount] {
        guard let data = defaults.data(forKey: Self.accountsKey),
              let decoded = try? JSONDecoder().decode([GoogleAccount].self, from: data) else { return [] }
        return decoded
    }

    private func saveAccounts() {
        if let data = try? JSONEncoder().encode(accounts) {
            defaults.set(data, forKey: Self.accountsKey)
        }
    }

    /// Adopts a token stored by the earlier single-account build so an existing
    /// sign-in survives the upgrade.
    private func migrateLegacyAccountIfNeeded() {
        guard loadAccounts().isEmpty,
              let token = KeychainStore.get(Self.legacyRefreshTokenKey) else { return }
        let id = UUID()
        KeychainStore.set(token, for: "refreshToken.\(id.uuidString)")
        KeychainStore.delete(Self.legacyRefreshTokenKey)
        accounts = [GoogleAccount(id: id, email: nil)]
        saveAccounts()
    }

    // MARK: - Networking

    private func get<T: Decodable>(url: URL, token: String) async throws -> T {
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        try Self.validate(response, data: data)
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func send(method: String, url: URL, token: String, body: Data?) async throws -> Data {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        try Self.validate(response, data: data)
        return data
    }

    private static func validate(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else { return }
        guard (200...299).contains(http.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
            throw GoogleError.api(message)
        }
    }
}
