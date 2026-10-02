import Foundation
import SwiftUI

/// RFC 3339 / all-day date formatting for the Google Calendar API.
enum GoogleDateFormat {
    private static let rfc3339Formatter = ISO8601DateFormatter()

    private static let allDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = .current
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    static func rfc3339(_ date: Date) -> String {
        rfc3339Formatter.string(from: date)
    }

    static func parseRFC3339(_ string: String) -> Date? {
        rfc3339Formatter.date(from: string) ?? {
            let withFraction = ISO8601DateFormatter()
            withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            return withFraction.date(from: string)
        }()
    }

    static func allDayString(_ date: Date) -> String {
        allDayFormatter.string(from: date)
    }

    /// An RFC 5545 `UNTIL` value immediately before the first occurrence to remove.
    static func recurrenceEnd(before date: Date, isAllDay: Bool) -> String {
        if isAllDay {
            let previousDay = Calendar(identifier: .gregorian).date(byAdding: .day, value: -1, to: date) ?? date
            return allDayString(previousDay)
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        return formatter.string(from: date.addingTimeInterval(-1))
    }

    static func parseAllDay(_ string: String) -> Date? {
        allDayFormatter.date(from: string)
    }
}

extension CalendarItem {
    /// Builds an item from a Google event, or nil if it has no usable time.
    init?(googleEvent event: GoogleAPI.Event, calendarID: String, color: Color) {
        guard let id = event.id else { return nil }
        let (start, isAllDay) = Self.date(from: event.start)
        let (end, _) = Self.date(from: event.end)
        guard start != nil || end != nil else { return nil }

        let conference = event.hangoutLink.flatMap(URL.init(string:))
            ?? event.conferenceData?.entryPoints?
                .first { $0.entryPointType == "video" }?.uri.flatMap(URL.init(string:))
            ?? ConferenceCallDetector.detectURL(
                location: event.location, notes: event.description, url: nil
            )
        let alarmOffsets = (event.reminders?.overrides ?? []).compactMap(\.minutes)
        let isRecurring = event.recurringEventId != nil || !(event.recurrence?.isEmpty ?? true)
        let attendees = (event.attendees ?? []).compactMap { $0.displayName ?? $0.email }

        self.init(
            id: id,
            kind: .event,
            title: event.summary?.nilIfEmpty ?? "New Event",
            calendarID: calendarID,
            calendarColor: color,
            startDate: start,
            endDate: end ?? start,
            isAllDay: isAllDay,
            location: event.location?.nilIfEmpty,
            locationDetails: nil,
            notes: event.description?.nilIfEmpty,
            url: event.htmlLink.flatMap(URL.init(string:)),
            hasAlarms: !(event.reminders?.overrides?.isEmpty ?? true),
            alarmOffsetsMinutes: alarmOffsets,
            hasRecurrence: isRecurring,
            seriesID: event.recurringEventId,
            isCompleted: false,
            priority: 0,
            attendeeNames: attendees,
            organizerName: event.organizer?.displayName,
            conferenceURL: conference,
            provider: .google
        )
    }

    private static func date(from dateTime: GoogleAPI.EventDateTime?) -> (date: Date?, isAllDay: Bool) {
        guard let dateTime else { return (nil, false) }
        if let dateString = dateTime.date {
            return (GoogleDateFormat.parseAllDay(dateString), true)
        }
        if let dateTimeString = dateTime.dateTime {
            return (GoogleDateFormat.parseRFC3339(dateTimeString), false)
        }
        return (nil, false)
    }
}

extension EventDraft {
    /// Reconstructs an editable draft from a Google event snapshot.
    init(googleItem item: CalendarItem) {
        self.init(
            kind: .event,
            title: item.title,
            location: item.location,
            locationDetails: item.locationDetails,
            startDate: item.startDate,
            endDate: item.endDate,
            isAllDay: item.isAllDay,
            calendarID: item.calendarID,
            url: item.url,
            notes: item.notes,
            attendeeNames: item.attendeeNames
        )
    }
}

/// Serializes an `EventDraft` into a Google Calendar API event body.
enum GoogleEventBody {
    static func json(from draft: EventDraft) -> Data {
        var body: [String: Any] = [
            "summary": draft.title,
        ]
        if let location = draft.location { body["location"] = location }
        if let notes = draft.notes { body["description"] = notes }

        let start = draft.startDate ?? .now
        let end = draft.endDate ?? start.addingTimeInterval(3600)
        if draft.isAllDay {
            body["start"] = ["date": GoogleDateFormat.allDayString(start)]
            body["end"] = ["date": GoogleDateFormat.allDayString(end.addingTimeInterval(1))]
        } else {
            body["start"] = ["dateTime": GoogleDateFormat.rfc3339(start), "timeZone": TimeZone.current.identifier]
            body["end"] = ["dateTime": GoogleDateFormat.rfc3339(end), "timeZone": TimeZone.current.identifier]
        }

        if !draft.alarmOffsetsMinutes.isEmpty {
            body["reminders"] = [
                "useDefault": false,
                "overrides": draft.alarmOffsetsMinutes.map { ["method": "popup", "minutes": $0] },
            ]
        }
        if let recurrence = recurrenceRule(from: draft.recurrence) {
            body["recurrence"] = [recurrence]
        }
        return (try? JSONSerialization.data(withJSONObject: body)) ?? Data()
    }

    /// Builds a single RRULE string from the draft's recurrence.
    private static func recurrenceRule(from recurrence: EventDraft.Recurrence?) -> String? {
        guard let recurrence else { return nil }
        let frequency = switch recurrence.frequency {
        case .daily: "DAILY"
        case .weekly: "WEEKLY"
        case .monthly: "MONTHLY"
        case .yearly: "YEARLY"
        }
        var rule = "RRULE:FREQ=\(frequency);INTERVAL=\(max(1, recurrence.interval))"
        if !recurrence.daysOfTheWeek.isEmpty {
            let days = ["SU", "MO", "TU", "WE", "TH", "FR", "SA"]
            let byday = recurrence.daysOfTheWeek.compactMap { index -> String? in
                (1...7).contains(index) ? days[index - 1] : nil
            }
            rule += ";BYDAY=\(byday.joined(separator: ","))"
        }
        if let count = recurrence.occurrenceCount {
            rule += ";COUNT=\(count)"
        } else if let endDate = recurrence.endDate {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
            formatter.timeZone = TimeZone(identifier: "UTC")
            rule += ";UNTIL=\(formatter.string(from: endDate))"
        }
        return rule
    }
}

extension Color {
    /// Parses a `#RRGGBB` hex string.
    init?(hex: String?) {
        guard var hex else { return nil }
        hex = hex.trimmingCharacters(in: .whitespaces)
        if hex.hasPrefix("#") { hex.removeFirst() }
        guard hex.count == 6, let value = Int(hex, radix: 16) else { return nil }
        self.init(
            .sRGB,
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}
