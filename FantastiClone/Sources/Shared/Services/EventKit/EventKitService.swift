import EventKit
import Foundation
import SwiftUI

/// Wraps `EKEventStore` behind an observable, main-actor API.
/// Because it talks to the system calendar database, events and reminders
/// created here sync through iCloud (or Google/Exchange) automatically.
@MainActor
@Observable
final class EventKitService {
    enum ServiceError: LocalizedError {
        case accessDenied
        case calendarNotFound
        case calendarSourceNotFound
        case itemNotFound

        var errorDescription: String? {
            switch self {
            case .accessDenied: "Calendar access was denied. Grant access in System Settings."
            case .calendarNotFound: "The selected calendar could not be found."
            case .calendarSourceNotFound: "The selected calendar account could not be found."
            case .itemNotFound: "The event or task could not be found."
            }
        }
    }

    private let store = EKEventStore()

    private(set) var hasEventAccess = false
    private(set) var hasReminderAccess = false

    private(set) var eventCalendars: [CalendarInfo] = []
    private(set) var reminderLists: [CalendarInfo] = []

    /// Incremented whenever the underlying database changes so views can refetch.
    private(set) var changeToken = 0

    var allCalendars: [CalendarInfo] { eventCalendars + reminderLists }

    var defaultEventCalendarID: String? {
        store.defaultCalendarForNewEvents?.calendarIdentifier
    }

    var defaultReminderListID: String? {
        store.defaultCalendarForNewReminders()?.calendarIdentifier
    }

    init() {
        NotificationCenter.default.addObserver(
            forNotification: .EKEventStoreChanged, object: store
        ) { [weak self] in
            self?.storeDidChange()
        }
    }

    private func storeDidChange() {
        reloadCalendars()
        changeToken += 1
    }

    // MARK: - Access

    func requestAccess() async {
        hasEventAccess = (try? await store.requestFullAccessToEvents()) ?? false
        hasReminderAccess = (try? await store.requestFullAccessToReminders()) ?? false
        reloadCalendars()
        changeToken += 1
    }

    private func reloadCalendars() {
        eventCalendars = store.calendars(for: .event).map { CalendarInfo(ekCalendar: $0, kind: .events) }
            .sorted { ($0.sourceName, $0.title) < ($1.sourceName, $1.title) }
        reminderLists = store.calendars(for: .reminder).map { CalendarInfo(ekCalendar: $0, kind: .reminders) }
            .sorted { ($0.sourceName, $0.title) < ($1.sourceName, $1.title) }
    }

    // MARK: - Calendar creation

    /// Writable accounts that can host the requested type of calendar item.
    func calendarSources(for kind: CalendarInfo.Kind) -> [CalendarSource] {
        let existing = kind == .events ? eventCalendars : reminderLists
        let writableIDs = Set(existing.filter(\.allowsModifications).map(\.sourceName))
        return store.sources
            .filter { source in
                guard !source.sourceIdentifier.isEmpty else { return false }
                // An account already backing a writable calendar/list is safe for creation.
                return writableIDs.contains(source.title)
                    || source.sourceType == .local
                    || source.sourceType == .calDAV
                    || source.sourceType == .exchange
            }
            .map { CalendarSource(id: $0.sourceIdentifier, title: $0.title) }
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    @discardableResult
    func createCalendar(title: String, kind: CalendarInfo.Kind, sourceID: String) throws -> CalendarInfo {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { throw ServiceError.calendarNotFound }
        guard let source = store.sources.first(where: { $0.sourceIdentifier == sourceID }) else {
            throw ServiceError.calendarSourceNotFound
        }
        let entityType: EKEntityType = kind == .events ? .event : .reminder
        let calendar = EKCalendar(for: entityType, eventStore: store)
        calendar.title = trimmedTitle
        calendar.source = source
        try store.saveCalendar(calendar, commit: true)
        reloadCalendars()
        changeToken += 1
        return CalendarInfo(ekCalendar: calendar, kind: kind)
    }

    // MARK: - Fetching

    /// Events overlapping `interval`, optionally limited to a set of calendar IDs.
    func events(in interval: DateInterval, calendarIDs: Set<String>? = nil) -> [CalendarItem] {
        guard hasEventAccess else { return [] }
        let calendars = ekEventCalendars(matching: calendarIDs)
        if calendarIDs != nil, calendars.isEmpty { return [] }
        let predicate = store.predicateForEvents(
            withStart: interval.start, end: interval.end, calendars: calendars.isEmpty ? nil : calendars
        )
        return store.events(matching: predicate).map(CalendarItem.init(ekEvent:))
    }

    /// Reminders due within `interval`, plus (optionally) overdue and undated ones.
    func reminders(
        in interval: DateInterval,
        calendarIDs: Set<String>? = nil,
        includeCompleted: Bool = true
    ) async -> [CalendarItem] {
        guard hasReminderAccess else { return [] }
        let calendars = ekReminderLists(matching: calendarIDs)
        if calendarIDs != nil, calendars.isEmpty { return [] }

        var results: [EKReminder] = []
        let incomplete = store.predicateForIncompleteReminders(
            withDueDateStarting: interval.start, ending: interval.end,
            calendars: calendars.isEmpty ? nil : calendars
        )
        results += await fetchReminders(matching: incomplete)
        if includeCompleted {
            let complete = store.predicateForCompletedReminders(
                withCompletionDateStarting: interval.start, ending: interval.end,
                calendars: calendars.isEmpty ? nil : calendars
            )
            results += await fetchReminders(matching: complete)
        }
        var seen = Set<String>()
        return results.compactMap { reminder in
            guard seen.insert(reminder.calendarItemIdentifier).inserted else { return nil }
            return CalendarItem(ekReminder: reminder)
        }
    }

    /// Incomplete reminders with no due date, or due before now (for the "overdue" section).
    func overdueAndUndatedReminders(calendarIDs: Set<String>? = nil) async -> [CalendarItem] {
        guard hasReminderAccess else { return [] }
        let calendars = ekReminderLists(matching: calendarIDs)
        if calendarIDs != nil, calendars.isEmpty { return [] }
        let predicate = store.predicateForIncompleteReminders(
            withDueDateStarting: nil, ending: nil, calendars: calendars.isEmpty ? nil : calendars
        )
        let all = await fetchReminders(matching: predicate)
        let startOfToday = Calendar.current.startOfDay(for: .now)
        return all
            .filter { reminder in
                guard let due = reminder.dueDateComponents?.date else { return true }
                return due < startOfToday
            }
            .map(CalendarItem.init(ekReminder:))
    }

    private func fetchReminders(matching predicate: NSPredicate) async -> [EKReminder] {
        // EventKit calls back on an internal queue; EKReminder isn't Sendable,
        // so box the array to hop it back to the main actor.
        let box: UncheckedSendable<[EKReminder]> = await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { reminders in
                continuation.resume(returning: UncheckedSendable(value: reminders ?? []))
            }
        }
        return box.value
    }

    /// Case-insensitive title/location/notes search across a wide date window.
    func search(_ query: String, calendarIDs: Set<String>? = nil) async -> [CalendarItem] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return [] }
        let window = DateInterval(
            start: Date.now.adding(days: -365),
            end: Date.now.adding(days: 365)
        )
        let events = events(in: window, calendarIDs: calendarIDs)
        let tasks = await reminders(in: window, calendarIDs: calendarIDs)
        return (events + tasks)
            .filter { $0.matches(query: trimmed) }
            .sorted { ($0.displayDate ?? .distantPast) < ($1.displayDate ?? .distantPast) }
    }

    // MARK: - Saving

    @discardableResult
    func save(draft: EventDraft) throws -> String {
        draft.isTask ? try saveTask(draft: draft, existingID: nil) : try saveEvent(draft: draft, existingID: nil)
    }

    func update(itemID: String, with draft: EventDraft) throws {
        if draft.isTask {
            try saveTask(draft: draft, existingID: itemID)
        } else {
            try saveEvent(draft: draft, existingID: itemID)
        }
    }

    @discardableResult
    private func saveEvent(draft: EventDraft, existingID: String?) throws -> String {
        guard hasEventAccess else { throw ServiceError.accessDenied }
        let event: EKEvent
        if let existingID {
            guard let existing = store.event(withIdentifier: existingID) else {
                throw ServiceError.itemNotFound
            }
            event = existing
        } else {
            event = EKEvent(eventStore: store)
        }
        event.apply(draft: draft, in: store)
        try store.save(event, span: .futureEvents, commit: true)
        return event.eventIdentifier ?? ""
    }

    @discardableResult
    private func saveTask(draft: EventDraft, existingID: String?) throws -> String {
        guard hasReminderAccess else { throw ServiceError.accessDenied }
        let reminder: EKReminder
        if let existingID, let existing = store.calendarItem(withIdentifier: existingID) as? EKReminder {
            reminder = existing
        } else if existingID != nil {
            throw ServiceError.itemNotFound
        } else {
            reminder = EKReminder(eventStore: store)
        }
        reminder.apply(draft: draft, in: store)
        try store.save(reminder, commit: true)
        return reminder.calendarItemIdentifier
    }

    // MARK: - Item operations

    func delete(item: CalendarItem, scope: EventDeletionScope = .thisAndFutureOccurrences) throws {
        switch item.kind {
        case .event:
            // `event(withIdentifier:)` can return a recurrence's master event.
            // Resolve from an occurrence predicate instead, so the span begins on
            // exactly the date the user selected.
            guard let event = eventOccurrence(for: item) else { throw ServiceError.itemNotFound }
            try store.remove(event, span: scope.eventKitSpan, commit: true)
        case .task:
            guard let reminder = store.calendarItem(withIdentifier: item.id) as? EKReminder else {
                throw ServiceError.itemNotFound
            }
            try store.remove(reminder, commit: true)
        }
    }

    func toggleCompletion(taskID: String) throws {
        guard let reminder = store.calendarItem(withIdentifier: taskID) as? EKReminder else {
            throw ServiceError.itemNotFound
        }
        reminder.isCompleted.toggle()
        try store.save(reminder, commit: true)
    }

    /// Rebuilds an editable draft from a stored item so the editor can round-trip it.
    func draft(for item: CalendarItem) -> EventDraft? {
        switch item.kind {
        case .event:
            store.event(withIdentifier: item.id).map(EventDraft.init(ekEvent:))
        case .task:
            (store.calendarItem(withIdentifier: item.id) as? EKReminder).map(EventDraft.init(ekReminder:))
        }
    }

    // MARK: - Helpers

    /// Returns the concrete expanded occurrence selected by the user, not its series master.
    private func eventOccurrence(for item: CalendarItem) -> EKEvent? {
        guard let startDate = item.startDate,
              let calendar = store.calendar(withIdentifier: item.calendarID) else {
            return store.event(withIdentifier: item.id)
        }
        let duration = max(item.duration, 1)
        let predicate = store.predicateForEvents(
            withStart: startDate.addingTimeInterval(-1),
            end: startDate.addingTimeInterval(duration + 1),
            calendars: [calendar]
        )
        let candidates = store.events(matching: predicate)
        let seriesID = item.seriesID
        let matchesStart = { (event: EKEvent) in
            abs(event.startDate.timeIntervalSince(startDate)) < 1
        }
        return candidates.first { event in
            matchesStart(event)
                && (seriesID == nil || event.calendarItemIdentifier == seriesID)
        } ?? candidates.first(where: matchesStart)
    }

    private func ekEventCalendars(matching ids: Set<String>?) -> [EKCalendar] {
        guard let ids else { return [] }
        return store.calendars(for: .event).filter { ids.contains($0.calendarIdentifier) }
    }

    private func ekReminderLists(matching ids: Set<String>?) -> [EKCalendar] {
        guard let ids else { return [] }
        return store.calendars(for: .reminder).filter { ids.contains($0.calendarIdentifier) }
    }

    func ekCalendar(withID id: String) -> EKCalendar? {
        store.calendars(for: .event).first { $0.calendarIdentifier == id }
            ?? store.calendars(for: .reminder).first { $0.calendarIdentifier == id }
    }
}

private struct UncheckedSendable<Value>: @unchecked Sendable {
    let value: Value
}

extension NotificationCenter {
    func addObserver(
        forNotification name: Notification.Name,
        object: AnyObject?,
        _ handler: @escaping @MainActor () -> Void
    ) {
        addObserver(forName: name, object: object, queue: .main) { _ in
            MainActor.assumeIsolated(handler)
        }
    }
}
