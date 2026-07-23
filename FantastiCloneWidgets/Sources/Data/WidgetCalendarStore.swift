import EventKit
import Foundation

/// Reads events and tasks straight from EventKit for the widget timeline.
/// A fresh `EKEventStore` lives entirely inside each async call, so it never
/// crosses a concurrency boundary.
struct WidgetCalendarStore {
    private struct UncheckedBox<Value>: @unchecked Sendable {
        let value: Value
    }

    func loadSnapshot(now: Date, calendarIDs: Set<String>?) async -> (events: [WidgetItem], tasks: [WidgetItem], hasAccess: Bool) {
        let store = EKEventStore()
        let granted = (try? await store.requestFullAccessToEvents()) ?? false
        guard granted else { return ([], [], false) }
        _ = try? await store.requestFullAccessToReminders()

        let events = fetchEvents(store: store, now: now, calendarIDs: calendarIDs)
        let tasks = await fetchTasks(store: store, now: now, calendarIDs: calendarIDs)
        return (events, tasks, true)
    }

    private func fetchEvents(store: EKEventStore, now: Date, calendarIDs: Set<String>?) -> [WidgetItem] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: 8, to: start) ?? start
        let calendars = calendarIDs.map { ids in
            store.calendars(for: .event).filter { ids.contains($0.calendarIdentifier) }
        }
        if calendarIDs != nil, calendars?.isEmpty == true { return [] }
        let predicate = store.predicateForEvents(
            withStart: start, end: end, calendars: (calendars?.isEmpty ?? true) ? nil : calendars
        )
        return store.events(matching: predicate)
            .filter { event in
                // Keep all-day events for today onward, and timed events not yet finished.
                if event.isAllDay { return true }
                return (event.endDate ?? event.startDate) >= now
            }
            .sorted { ($0.startDate ?? .distantPast) < ($1.startDate ?? .distantPast) }
            .prefix(40)
            .map(WidgetItem.init(event:))
    }

    private func fetchTasks(store: EKEventStore, now: Date, calendarIDs: Set<String>?) async -> [WidgetItem] {
        let calendars = calendarIDs.map { ids in
            store.calendars(for: .reminder).filter { ids.contains($0.calendarIdentifier) }
        }
        if calendarIDs != nil, calendars?.isEmpty == true { return [] }
        let predicate = store.predicateForIncompleteReminders(
            withDueDateStarting: nil, ending: nil, calendars: (calendars?.isEmpty ?? true) ? nil : calendars
        )
        let box: UncheckedBox<[EKReminder]> = await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { reminders in
                continuation.resume(returning: UncheckedBox(value: reminders ?? []))
            }
        }
        return box.value
            .sorted { lhs, rhs in
                let lhsDue = lhs.dueDateComponents?.date ?? .distantFuture
                let rhsDue = rhs.dueDateComponents?.date ?? .distantFuture
                return lhsDue < rhsDue
            }
            .prefix(20)
            .map(WidgetItem.init(reminder:))
    }
}

extension WidgetItem {
    init(event: EKEvent) {
        self.init(
            id: event.eventIdentifier ?? UUID().uuidString,
            title: event.title ?? "New Event",
            start: event.startDate,
            end: event.endDate,
            isAllDay: event.isAllDay,
            isTask: false,
            isCompleted: false,
            color: WidgetRGB(cgColor: event.calendar?.cgColor),
            location: event.location?.isEmpty == false ? event.location : nil,
            conferenceURL: WidgetConferenceDetector.url(location: event.location, notes: event.notes, url: event.url)
        )
    }

    init(reminder: EKReminder) {
        let due = reminder.dueDateComponents?.date
        self.init(
            id: reminder.calendarItemIdentifier,
            title: reminder.title ?? "New Task",
            start: due,
            end: due,
            isAllDay: reminder.dueDateComponents?.hour == nil,
            isTask: true,
            isCompleted: reminder.isCompleted,
            color: WidgetRGB(cgColor: reminder.calendar?.cgColor),
            location: nil,
            conferenceURL: nil
        )
    }
}
