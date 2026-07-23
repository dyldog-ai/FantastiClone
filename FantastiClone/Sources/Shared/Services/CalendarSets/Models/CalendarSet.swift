import Foundation

/// A named group of calendars and reminder lists that can be shown together,
/// like Fantastical's calendar sets ("Work", "Home", …).
struct CalendarSet: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var eventCalendarIDs: Set<String> = []
    var reminderListIDs: Set<String> = []

    var allIDs: Set<String> { eventCalendarIDs.union(reminderListIDs) }
}
