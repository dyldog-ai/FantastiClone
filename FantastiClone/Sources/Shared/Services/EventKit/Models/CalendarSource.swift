import Foundation

/// A writable EventKit account where a calendar or reminder list can be created.
struct CalendarSource: Identifiable, Hashable {
    let id: String
    let title: String
}
