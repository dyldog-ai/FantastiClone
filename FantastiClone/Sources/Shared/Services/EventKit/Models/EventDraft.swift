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
    /// Coordinates from a MapKit search; EventKit stores this as a structured location.
    var locationDetails: EventLocation?
    var startDate: Date?
    var endDate: Date?
    var isAllDay: Bool = false
    var calendarID: String?
    /// Minutes before the start when alerts fire.
    var alarmOffsetsMinutes: [Int] = []
    /// Overrides the calendar and app-wide prominent-alert preferences.
    var prominentAlertPreference: ProminentAlertPreference = .inherit
    var recurrence: Recurrence?
    var url: URL?
    var notes: String?
    var attendeeNames: [String] = []
    /// Tasks: 0 = none, 1 = high, 5 = medium, 9 = low (EventKit convention).
    var priority: Int = 0
    var timeZoneIdentifier: String?

    var isTask: Bool { kind == .task }

    private enum CodingKeys: String, CodingKey {
        case kind, title, location, locationDetails, startDate, endDate, isAllDay, calendarID
        case alarmOffsetsMinutes, prominentAlertPreference, recurrence, url, notes
        case attendeeNames, priority, timeZoneIdentifier
    }

    init(
        kind: Kind = .event,
        title: String = "",
        location: String? = nil,
        locationDetails: EventLocation? = nil,
        startDate: Date? = nil,
        endDate: Date? = nil,
        isAllDay: Bool = false,
        calendarID: String? = nil,
        alarmOffsetsMinutes: [Int] = [],
        prominentAlertPreference: ProminentAlertPreference = .inherit,
        recurrence: Recurrence? = nil,
        url: URL? = nil,
        notes: String? = nil,
        attendeeNames: [String] = [],
        priority: Int = 0,
        timeZoneIdentifier: String? = nil
    ) {
        self.kind = kind
        self.title = title
        self.location = location
        self.locationDetails = locationDetails
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
        self.calendarID = calendarID
        self.alarmOffsetsMinutes = alarmOffsetsMinutes
        self.prominentAlertPreference = prominentAlertPreference
        self.recurrence = recurrence
        self.url = url
        self.notes = notes
        self.attendeeNames = attendeeNames
        self.priority = priority
        self.timeZoneIdentifier = timeZoneIdentifier
    }

    /// Decodes templates created before prominent-alert preferences existed.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        kind = try container.decodeIfPresent(Kind.self, forKey: .kind) ?? .event
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        location = try container.decodeIfPresent(String.self, forKey: .location)
        locationDetails = try container.decodeIfPresent(EventLocation.self, forKey: .locationDetails)
        startDate = try container.decodeIfPresent(Date.self, forKey: .startDate)
        endDate = try container.decodeIfPresent(Date.self, forKey: .endDate)
        isAllDay = try container.decodeIfPresent(Bool.self, forKey: .isAllDay) ?? false
        calendarID = try container.decodeIfPresent(String.self, forKey: .calendarID)
        alarmOffsetsMinutes = try container.decodeIfPresent([Int].self, forKey: .alarmOffsetsMinutes) ?? []
        prominentAlertPreference = try container.decodeIfPresent(
            ProminentAlertPreference.self, forKey: .prominentAlertPreference
        ) ?? .inherit
        recurrence = try container.decodeIfPresent(Recurrence.self, forKey: .recurrence)
        url = try container.decodeIfPresent(URL.self, forKey: .url)
        notes = try container.decodeIfPresent(String.self, forKey: .notes)
        attendeeNames = try container.decodeIfPresent([String].self, forKey: .attendeeNames) ?? []
        priority = try container.decodeIfPresent(Int.self, forKey: .priority) ?? 0
        timeZoneIdentifier = try container.decodeIfPresent(String.self, forKey: .timeZoneIdentifier)
    }
}
