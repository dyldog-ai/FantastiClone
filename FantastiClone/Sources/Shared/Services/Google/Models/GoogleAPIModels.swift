import Foundation

/// Decodable DTOs mirroring the Google Calendar API v3 responses we use.
enum GoogleAPI {
    struct CalendarList: Decodable {
        let items: [CalendarListEntry]?
    }

    struct CalendarListEntry: Decodable {
        let id: String
        let summary: String?
        let backgroundColor: String?
        let accessRole: String?
        let primary: Bool?
    }

    struct EventList: Decodable {
        let items: [Event]?
    }

    struct Event: Decodable {
        let id: String?
        let summary: String?
        let location: String?
        let description: String?
        let htmlLink: String?
        let hangoutLink: String?
        let status: String?
        let start: EventDateTime?
        let end: EventDateTime?
        let recurringEventId: String?
        let recurrence: [String]?
        let attendees: [Attendee]?
        let organizer: Organizer?
        let conferenceData: ConferenceData?
        let reminders: Reminders?
    }

    struct EventDateTime: Decodable {
        let date: String?
        let dateTime: String?
        let timeZone: String?
    }

    struct Attendee: Decodable {
        let displayName: String?
        let email: String?
    }

    struct Organizer: Decodable {
        let displayName: String?
        let email: String?
    }

    struct ConferenceData: Decodable {
        let entryPoints: [EntryPoint]?
    }

    struct EntryPoint: Decodable {
        let entryPointType: String?
        let uri: String?
    }

    struct Reminders: Decodable {
        let overrides: [Override]?

        struct Override: Decodable {
            let minutes: Int?
        }
    }

    struct UserInfo: Decodable {
        let email: String?
    }
}
