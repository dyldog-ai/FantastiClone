import EventKit
import Foundation
import SwiftUI

// MARK: - EventKit → snapshots

extension CalendarInfo {
    init(ekCalendar: EKCalendar, kind: Kind) {
        self.init(
            id: ekCalendar.calendarIdentifier,
            kind: kind,
            title: ekCalendar.title,
            color: Color(cgColor: ekCalendar.cgColor ?? CGColor(red: 0.83, green: 0.24, blue: 0.18, alpha: 1)),
            sourceName: ekCalendar.source?.title ?? "",
            allowsModifications: ekCalendar.allowsContentModifications,
            isSubscribed: ekCalendar.isSubscribed
        )
    }
}

extension CalendarItem {
    init(ekEvent: EKEvent) {
        let attendees = (ekEvent.attendees ?? [])
            .filter { $0.participantType == .person }
            .compactMap(\.name)
        self.init(
            id: ekEvent.eventIdentifier ?? ekEvent.calendarItemIdentifier,
            kind: .event,
            title: ekEvent.title ?? "New Event",
            calendarID: ekEvent.calendar?.calendarIdentifier ?? "",
            calendarColor: Color(cgColor: ekEvent.calendar?.cgColor ?? CGColor(red: 0.83, green: 0.24, blue: 0.18, alpha: 1)),
            startDate: ekEvent.startDate,
            endDate: ekEvent.endDate,
            isAllDay: ekEvent.isAllDay,
            location: ekEvent.location?.nilIfEmpty,
            locationDetails: EventLocation(structuredLocation: ekEvent.structuredLocation),
            notes: ekEvent.notes?.nilIfEmpty,
            url: ekEvent.url,
            hasAlarms: ekEvent.hasAlarms,
            alarmOffsetsMinutes: Self.alarmOffsets(from: ekEvent.alarms),
            hasRecurrence: ekEvent.hasRecurrenceRules,
            // EventKit shares this value across the expanded occurrences of a series.
            seriesID: ekEvent.calendarItemIdentifier,
            isCompleted: false,
            priority: 0,
            attendeeNames: attendees,
            organizerName: ekEvent.organizer?.name,
            conferenceURL: ConferenceCallDetector.detectURL(
                location: ekEvent.location, notes: ekEvent.notes, url: ekEvent.url
            )
        )
    }

    init(ekReminder: EKReminder) {
        let due = ekReminder.dueDateComponents?.date
        let hasTime = ekReminder.dueDateComponents?.hour != nil
        self.init(
            id: ekReminder.calendarItemIdentifier,
            kind: .task,
            title: ekReminder.title ?? "New Task",
            calendarID: ekReminder.calendar?.calendarIdentifier ?? "",
            calendarColor: Color(cgColor: ekReminder.calendar?.cgColor ?? CGColor(red: 0.83, green: 0.24, blue: 0.18, alpha: 1)),
            startDate: due,
            endDate: due,
            isAllDay: !hasTime,
            location: ekReminder.location?.nilIfEmpty,
            locationDetails: nil,
            notes: ekReminder.notes?.nilIfEmpty,
            url: ekReminder.url,
            hasAlarms: ekReminder.hasAlarms,
            alarmOffsetsMinutes: Self.alarmOffsets(from: ekReminder.alarms),
            hasRecurrence: ekReminder.hasRecurrenceRules,
            seriesID: nil,
            isCompleted: ekReminder.isCompleted,
            priority: ekReminder.priority,
            attendeeNames: [],
            organizerName: nil,
            conferenceURL: nil
        )
    }

    func matches(query: String) -> Bool {
        [title, location, notes]
            .compactMap { $0 }
            .contains { $0.localizedCaseInsensitiveContains(query) }
    }

    /// Minutes-before offsets for the given alarms (relative alarms only).
    static func alarmOffsets(from alarms: [EKAlarm]?) -> [Int] {
        (alarms ?? [])
            .filter { $0.absoluteDate == nil }
            .map { Int((-$0.relativeOffset / 60).rounded()) }
    }
}

// MARK: - Drafts → EventKit

extension EKEvent {
    func apply(draft: EventDraft, in store: EKEventStore) {
        title = draft.title.nilIfEmpty ?? "New Event"
        location = draft.location
        structuredLocation = draft.locationDetails?.eventKitStructuredLocation
        isAllDay = draft.isAllDay
        let start = draft.startDate ?? .now
        startDate = start
        endDate = draft.endDate ?? start.addingTimeInterval(draft.isAllDay ? 0 : 3600)
        url = draft.url
        notes = draft.notes
        if let timeZoneIdentifier = draft.timeZoneIdentifier {
            timeZone = TimeZone(identifier: timeZoneIdentifier)
        }
        if calendar == nil || draft.calendarID != calendar?.calendarIdentifier {
            let calendars = store.calendars(for: .event)
            calendar = calendars.first { $0.calendarIdentifier == draft.calendarID }
                ?? calendar
                ?? store.defaultCalendarForNewEvents
                ?? calendars.first { $0.allowsContentModifications }
        }
        applyAlarms(draft.alarmOffsetsMinutes)
        applyRecurrence(draft.recurrence)
    }
}

extension EKReminder {
    func apply(draft: EventDraft, in store: EKEventStore) {
        title = draft.title.nilIfEmpty ?? "New Task"
        notes = draft.notes
        url = draft.url
        priority = draft.priority
        if let due = draft.startDate {
            var components: Set<Calendar.Component> = [.year, .month, .day]
            if !draft.isAllDay {
                components.formUnion([.hour, .minute])
            }
            dueDateComponents = Calendar.current.dateComponents(components, from: due)
        } else {
            dueDateComponents = nil
        }
        if calendar == nil || draft.calendarID != calendar?.calendarIdentifier {
            let lists = store.calendars(for: .reminder)
            calendar = lists.first { $0.calendarIdentifier == draft.calendarID }
                ?? calendar
                ?? store.defaultCalendarForNewReminders()
                ?? lists.first { $0.allowsContentModifications }
        }
        applyAlarms(draft.alarmOffsetsMinutes)
        applyRecurrence(draft.recurrence)
    }
}

extension EKCalendarItem {
    fileprivate func applyAlarms(_ offsetsMinutes: [Int]) {
        alarms?.forEach(removeAlarm)
        for offset in offsetsMinutes {
            addAlarm(EKAlarm(relativeOffset: TimeInterval(-offset * 60)))
        }
    }

    fileprivate func applyRecurrence(_ recurrence: EventDraft.Recurrence?) {
        recurrenceRules?.forEach(removeRecurrenceRule)
        guard let recurrence else { return }
        let frequency: EKRecurrenceFrequency = switch recurrence.frequency {
        case .daily: .daily
        case .weekly: .weekly
        case .monthly: .monthly
        case .yearly: .yearly
        }
        var end: EKRecurrenceEnd?
        if let endDate = recurrence.endDate {
            end = EKRecurrenceEnd(end: endDate)
        } else if let count = recurrence.occurrenceCount {
            end = EKRecurrenceEnd(occurrenceCount: count)
        }
        let days = recurrence.daysOfTheWeek.compactMap { rawValue in
            EKWeekday(rawValue: rawValue).map { EKRecurrenceDayOfWeek($0) }
        }
        let rule = EKRecurrenceRule(
            recurrenceWith: frequency,
            interval: max(1, recurrence.interval),
            daysOfTheWeek: days.isEmpty ? nil : days,
            daysOfTheMonth: nil,
            monthsOfTheYear: nil,
            weeksOfTheYear: nil,
            daysOfTheYear: nil,
            setPositions: nil,
            end: end
        )
        addRecurrenceRule(rule)
    }
}

// MARK: - EventKit → drafts

extension EventDraft {
    init(ekEvent: EKEvent) {
        self.init(
            kind: .event,
            title: ekEvent.title ?? "",
            location: ekEvent.location?.nilIfEmpty,
            locationDetails: EventLocation(structuredLocation: ekEvent.structuredLocation),
            startDate: ekEvent.startDate,
            endDate: ekEvent.endDate,
            isAllDay: ekEvent.isAllDay,
            calendarID: ekEvent.calendar?.calendarIdentifier,
            alarmOffsetsMinutes: Self.alarmOffsets(from: ekEvent.alarms),
            recurrence: Self.recurrence(from: ekEvent.recurrenceRules?.first),
            url: ekEvent.url,
            notes: ekEvent.notes?.nilIfEmpty,
            attendeeNames: (ekEvent.attendees ?? []).compactMap(\.name),
            priority: 0,
            timeZoneIdentifier: ekEvent.timeZone?.identifier
        )
    }

    init(ekReminder: EKReminder) {
        let due = ekReminder.dueDateComponents?.date
        self.init(
            kind: .task,
            title: ekReminder.title ?? "",
            location: ekReminder.location?.nilIfEmpty,
            locationDetails: nil,
            startDate: due,
            endDate: due,
            isAllDay: ekReminder.dueDateComponents?.hour == nil,
            calendarID: ekReminder.calendar?.calendarIdentifier,
            alarmOffsetsMinutes: Self.alarmOffsets(from: ekReminder.alarms),
            recurrence: Self.recurrence(from: ekReminder.recurrenceRules?.first),
            url: ekReminder.url,
            notes: ekReminder.notes?.nilIfEmpty,
            attendeeNames: [],
            priority: ekReminder.priority,
            timeZoneIdentifier: nil
        )
    }

    private static func alarmOffsets(from alarms: [EKAlarm]?) -> [Int] {
        (alarms ?? []).map { Int(-$0.relativeOffset / 60) }
    }

    private static func recurrence(from rule: EKRecurrenceRule?) -> Recurrence? {
        guard let rule else { return nil }
        let frequency: Recurrence.Frequency = switch rule.frequency {
        case .daily: .daily
        case .weekly: .weekly
        case .monthly: .monthly
        case .yearly: .yearly
        @unknown default: .weekly
        }
        return Recurrence(
            frequency: frequency,
            interval: rule.interval,
            daysOfTheWeek: (rule.daysOfTheWeek ?? []).map { $0.dayOfTheWeek.rawValue },
            endDate: rule.recurrenceEnd?.endDate,
            occurrenceCount: rule.recurrenceEnd.flatMap { $0.occurrenceCount > 0 ? $0.occurrenceCount : nil }
        )
    }
}

extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}
