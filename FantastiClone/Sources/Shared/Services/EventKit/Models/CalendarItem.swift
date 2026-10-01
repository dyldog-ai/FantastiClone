import Foundation
import SwiftUI

/// Which backend an item came from, so mutations route to the right service.
enum ItemProvider: Hashable, Sendable {
    case eventKit
    case google
}

/// An immutable snapshot of a calendar event or task, safe to hand to views.
struct CalendarItem: Identifiable, Hashable {
    enum Kind: Hashable {
        case event
        case task
    }

    let id: String
    let kind: Kind
    let title: String
    let calendarID: String
    let calendarColor: Color
    let startDate: Date?
    let endDate: Date?
    let isAllDay: Bool
    let location: String?
    /// Structured location preserved by EventKit for map opening and travel estimates.
    let locationDetails: EventLocation?
    let notes: String?
    let url: URL?
    let hasAlarms: Bool
    /// Minutes before `startDate` at which alerts should fire (empty = none).
    let alarmOffsetsMinutes: [Int]
    let hasRecurrence: Bool
    /// Stable identifier of a repeating series when the provider exposes one.
    var seriesID: String? = nil
    let isCompleted: Bool
    let priority: Int
    let attendeeNames: [String]
    let organizerName: String?
    let conferenceURL: URL?
    var provider: ItemProvider = .eventKit

    var isTask: Bool { kind == .task }

    /// The day the item should be listed under (due date for tasks).
    var displayDate: Date? { startDate ?? endDate }

    var duration: TimeInterval {
        guard let startDate, let endDate else { return 0 }
        return endDate.timeIntervalSince(startDate)
    }

    /// True when a task has a due date earlier than today.
    func isOverdue(now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard isTask, !isCompleted, let due = displayDate else { return false }
        return due < calendar.startOfDay(for: now)
    }
}
