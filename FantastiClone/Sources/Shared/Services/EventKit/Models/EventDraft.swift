import Foundation

/// A mutable, storable description of an event or task being created or edited.
/// Produced by the natural language parser and the editor UI, consumed by `EventKitService`.
struct EventDraft: Codable, Hashable {
    enum Kind: String, Codable {
        case event
        case task
    }

    struct Recurrence: Codable, Hashable {
        enum Frequency: String, Codable, CaseIterable, Identifiable {
            case daily, weekly, monthly, yearly
            var id: String { rawValue }

            var displayName: String { rawValue.capitalized }

            /// "day", "week", "month", "year" — for phrases like "every 2 weeks".
            var unitName: String {
                switch self {
                case .daily: "day"
                case .weekly: "week"
                case .monthly: "month"
                case .yearly: "year"
                }
            }
        }

        var frequency: Frequency
        var interval: Int = 1
        /// Weekdays (1 = Sunday … 7 = Saturday) for weekly rules, e.g. "every weekday".
        var daysOfTheWeek: [Int] = []
        var endDate: Date?
        var occurrenceCount: Int?
    }

    var kind: Kind = .event
    var title: String = ""
    var location: String?
    var startDate: Date?
    var endDate: Date?
    var isAllDay: Bool = false
    var calendarID: String?
    /// Minutes before the start when alerts fire.
    var alarmOffsetsMinutes: [Int] = []
    var recurrence: Recurrence?
    var url: URL?
    var notes: String?
    var attendeeNames: [String] = []
    /// Tasks: 0 = none, 1 = high, 5 = medium, 9 = low (EventKit convention).
    var priority: Int = 0
    var timeZoneIdentifier: String?

    var isTask: Bool { kind == .task }
}
