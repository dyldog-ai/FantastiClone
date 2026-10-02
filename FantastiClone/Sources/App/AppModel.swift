import Foundation
import SwiftUI
import WidgetKit

/// Root state for the whole app: services, navigation, and the loaded agenda window.
@MainActor
@Observable
final class AppModel {
    let events = EventKitService()
    let settings = SettingsStore()
    let calendarSets = CalendarSetsStore()
    let templates = TemplatesStore()
    let weather = WeatherService()
    let google = GoogleCalendarService()
    let notifications = NotificationService()

    var selectedDate: Date = Calendar.current.startOfDay(for: .now)
    var viewKind: CalendarViewKind {
        didSet { settings.lastSelectedCalendarView = viewKind }
    }
    var searchPresented = false
    var goToDatePresented = false
    var calendarsPresented = false

    /// Draft being edited in a sheet; `editingItemID` is set when editing an existing item.
    var editorDraft: EventDraft?
    var editingItemID: String?
    /// Item shown in the detail popover/sheet.
    var selectedItem: CalendarItem?

    var lastErrorMessage: String?

    private(set) var itemsByDay: [Date: [CalendarItem]] = [:]
    private(set) var overdueTasks: [CalendarItem] = []
    private(set) var loadedInterval: DateInterval?
    /// Bumped after every agenda load so lists can re-scroll to the selection.
    private(set) var agendaVersion = 0
    private var lastLoadKey: String?

    init() {
        viewKind = settings.lastSelectedCalendarView
    }

    var calendar: Calendar { settings.calendar }

    var parser: NaturalLanguageParser {
        NaturalLanguageParser(
            calendar: calendar,
            defaultEventDurationMinutes: settings.defaultEventDurationMinutes
        )
    }

    var visibleCalendarIDs: Set<String>? {
        calendarSets.visibleCalendarIDs()
    }

    /// Calendars the loaded agenda should include. The Busy view uses its own
    /// dedicated set; every other view uses the active calendar set.
    var agendaFilterIDs: Set<String>? {
        viewKind == .busy ? calendarSets.busySet.allIDs : visibleCalendarIDs
    }

    /// Seeds the Busy set with all event calendars the first time they're known.
    func seedBusySetIfNeeded() {
        calendarSets.seedBusySetIfNeeded(eventCalendarIDs: allEventCalendars.map(\.id))
    }

    /// Whether a calendar is currently shown (all are shown when no set is active).
    func isVisible(_ calendar: CalendarInfo) -> Bool {
        visibleCalendarIDs?.contains(calendar.id) ?? true
    }

    /// Toggles one calendar's visibility, editing the active set — or creating an
    /// ad-hoc set when "All Calendars" is active — like Fantastical's checkboxes.
    func toggleVisibility(of calendar: CalendarInfo) {
        if var active = calendarSets.activeSet {
            if calendar.kind == .events {
                active.eventCalendarIDs.toggleMembership(of: calendar.id)
            } else {
                active.reminderListIDs.toggleMembership(of: calendar.id)
            }
            calendarSets.update(active)
        } else {
            var set = CalendarSet(
                name: "Custom",
                eventCalendarIDs: Set(allEventCalendars.map(\.id)),
                reminderListIDs: Set(events.reminderLists.map(\.id))
            )
            if calendar.kind == .events {
                set.eventCalendarIDs.remove(calendar.id)
            } else {
                set.reminderListIDs.remove(calendar.id)
            }
            calendarSets.add(set)
            calendarSets.activeSetID = set.id
        }
    }

    // MARK: - Lifecycle

    func start() async {
        await events.requestAccess()
        await google.restore()
        await notifications.requestAuthorization()
        seedBusySetIfNeeded()
        await reloadAgenda()
        await weather.refresh(city: settings.weatherCity)
    }

    /// Every event calendar the user can pick from: system calendars plus Google.
    var allEventCalendars: [CalendarInfo] {
        events.eventCalendars + google.calendars
    }

    /// Changes when anything affecting the agenda changes (observed by views via `.task(id:)`).
    var agendaReloadKey: String {
        // The Busy view keys on its own set's contents; other views on the active
        // set, so switching into/out of Busy or editing either set reloads.
        let filterKey = viewKind == .busy
            ? "busy-\(calendarSets.busySet.allIDs.sorted().joined(separator: ","))"
            : "set-\(calendarSets.activeSetID?.uuidString ?? "all")"
        let outOfWindow = needsWiderWindow ? dayKey(selectedDate) : "in-window"
        return "\(events.changeToken)-\(google.stateToken)-\(filterKey)-\(outOfWindow)-\(settings.showCompletedTasks)"
    }

    /// True when the selection has moved close to the edge of the loaded window.
    private var needsWiderWindow: Bool {
        guard let loadedInterval else { return true }
        let margin = DateInterval(
            start: loadedInterval.start.adding(months: 1, calendar),
            end: loadedInterval.end.adding(months: -1, calendar)
        )
        return !margin.contains(selectedDate)
    }

    func reloadAgendaIfNeeded() async {
        guard lastLoadKey != agendaReloadKey else { return }
        await reloadAgenda()
    }

    func reloadAgenda() async {
        let today = calendar.startOfDay(for: .now)
        let anchor = min(selectedDate, today)
        let interval = DateInterval(
            start: anchor.adding(months: -3, calendar).startOfMonth(calendar),
            end: max(selectedDate, today).adding(months: 13, calendar).startOfMonth(calendar)
        )
        loadedInterval = interval

        let filterIDs = agendaFilterIDs
        let eventItems = events.events(in: interval, calendarIDs: filterIDs)
        let taskItems = await events.reminders(
            in: interval,
            calendarIDs: filterIDs,
            includeCompleted: settings.showCompletedTasks
        )
        overdueTasks = await events.overdueAndUndatedReminders(calendarIDs: filterIDs)
        let googleItems = await google.events(in: interval, calendarIDs: filterIDs)
        let allItems = eventItems + taskItems + googleItems
        itemsByDay = Self.group(items: allItems, calendar: calendar)
        lastLoadKey = agendaReloadKey
        agendaVersion += 1
        await notifications.reschedule(with: allItems, calendar: calendar) { [settings] item in
            settings.usesProminentAlerts(for: item)
        }
        // Refresh the widgets whenever the agenda changes (new events, edits,
        // calendar-set switches, EventKit changes from other apps).
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Buckets items by day, spreading multi-day events across every day they touch.
    private static func group(items: [CalendarItem], calendar: Calendar) -> [Date: [CalendarItem]] {
        var result: [Date: [CalendarItem]] = [:]
        for item in items {
            guard let start = item.displayDate else { continue }
            let firstDay = calendar.startOfDay(for: start)
            var lastDay = firstDay
            if item.kind == .event, let end = item.endDate {
                // Exclusive end: an event ending exactly at midnight doesn't touch the next day.
                let inclusiveEnd = end > start ? end.addingTimeInterval(-1) : end
                lastDay = max(firstDay, calendar.startOfDay(for: inclusiveEnd))
            }
            var day = firstDay
            while day <= lastDay {
                result[day, default: []].append(item)
                day = day.adding(days: 1, calendar)
            }
        }
        for key in result.keys {
            result[key]?.sort { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay { return lhs.isAllDay }
                let lhsDate = lhs.displayDate ?? .distantPast
                let rhsDate = rhs.displayDate ?? .distantPast
                if lhsDate != rhsDate { return lhsDate < rhsDate }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
        }
        return result
    }

    // MARK: - Reading

    func items(on day: Date) -> [CalendarItem] {
        itemsByDay[calendar.startOfDay(for: day)] ?? []
    }

    /// The agenda list: days in `interval` that have items (today always included).
    func agendaDays(in interval: DateInterval) -> [DayAgenda] {
        let today = calendar.startOfDay(for: .now)
        var days: [DayAgenda] = itemsByDay
            .filter { interval.contains($0.key) }
            .map { DayAgenda(date: $0.key, items: $0.value) }
        if interval.contains(today), !days.contains(where: { $0.date == today }) {
            days.append(DayAgenda(date: today, items: []))
        }
        return days.sorted { $0.date < $1.date }
    }

    // MARK: - Mutations

    func createItem(from input: String) {
        let result = parser.parse(input)
        var draft = result.draft
        applyDefaults(to: &draft, calendarKeyword: result.calendarKeyword)
        do {
            try events.save(draft: draft)
            if let start = draft.startDate {
                selectedDate = calendar.startOfDay(for: start)
            }
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    /// Fills in calendar and alert defaults the parser couldn't know about.
    func applyDefaults(to draft: inout EventDraft, calendarKeyword: String?) {
        if let keyword = calendarKeyword?.lowercased() {
            let candidates = draft.isTask ? events.reminderLists : events.eventCalendars
            if let matched = candidates.first(where: { $0.title.lowercased().hasPrefix(keyword) }) {
                draft.calendarID = matched.id
            }
        }
        if draft.calendarID == nil {
            draft.calendarID = draft.isTask
                ? settings.defaultReminderListID ?? events.defaultReminderListID
                : settings.defaultCalendarID ?? events.defaultEventCalendarID
        }
        if draft.startDate == nil {
            let duration = TimeInterval(settings.defaultEventDurationMinutes * 60)
            if draft.isTask {
                draft.isAllDay = true
                draft.startDate = calendar.startOfDay(for: selectedDate)
            } else {
                let now = Date.now
                var start = calendar.date(
                    bySettingHour: calendar.component(.hour, from: now), minute: 0, second: 0,
                    of: selectedDate
                ) ?? selectedDate
                start = start.addingTimeInterval(3600)
                draft.startDate = start
                draft.endDate = start.addingTimeInterval(duration)
            }
        }
        if !draft.isTask, !draft.isAllDay, draft.alarmOffsetsMinutes.isEmpty,
           settings.defaultAlertMinutesTimed > 0 {
            draft.alarmOffsetsMinutes = [settings.defaultAlertMinutesTimed]
        }
    }

    func save(draft: EventDraft) {
        if google.isGoogleCalendar(draft.calendarID) {
            let editingID = editingItemID
            editorDraft = nil
            editingItemID = nil
            Task {
                do {
                    let itemID: String
                    if let editingID {
                        try await google.update(eventID: editingID, draft: draft)
                        itemID = editingID
                    } else {
                        itemID = try await google.create(draft: draft)
                    }
                    settings.setProminentAlertPreference(
                        draft.prominentAlertPreference,
                        forEventID: eventPreferenceKey(itemID: itemID, calendarID: draft.calendarID)
                    )
                    await reloadAgenda()
                } catch {
                    lastErrorMessage = error.localizedDescription
                }
            }
            return
        }
        do {
            let itemID: String
            if let editingItemID {
                try events.update(itemID: editingItemID, with: draft)
                itemID = editingItemID
            } else {
                itemID = try events.save(draft: draft)
            }
            settings.setProminentAlertPreference(
                draft.prominentAlertPreference,
                forEventID: eventPreferenceKey(itemID: itemID, calendarID: draft.calendarID)
            )
            editorDraft = nil
            editingItemID = nil
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    func delete(item: CalendarItem, scope: EventDeletionScope = .thisAndFutureOccurrences) {
        if item.provider == .google {
            if selectedItem?.id == item.id { selectedItem = nil }
            Task {
                do {
                    if scope == .thisOccurrence {
                        try await google.delete(calendarID: item.calendarID, eventID: item.id)
                    } else {
                        try await google.deleteFutureInstances(
                            calendarID: item.calendarID,
                            occurrenceID: item.id,
                            seriesID: item.seriesID,
                            firstFutureStart: item.startDate ?? .now,
                            isAllDay: item.isAllDay
                        )
                    }
                    settings.removeProminentAlertPreference(forEventID: eventPreferenceKey(for: item))
                    await reloadAgenda()
                } catch {
                    lastErrorMessage = error.localizedDescription
                }
            }
            return
        }
        do {
            try events.delete(item: item, scope: scope)
            settings.removeProminentAlertPreference(forEventID: eventPreferenceKey(for: item))
            if selectedItem?.id == item.id {
                selectedItem = nil
            }
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    func createCalendar(title: String, kind: CalendarInfo.Kind, sourceID: String) {
        do {
            _ = try events.createCalendar(title: title, kind: kind, sourceID: sourceID)
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    func toggleCompletion(of item: CalendarItem) {
        guard item.isTask else { return }
        do {
            try events.toggleCompletion(taskID: item.id)
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    func beginEditing(item: CalendarItem) {
        let draft: EventDraft?
        if item.provider == .google {
            draft = EventDraft(googleItem: item)
        } else {
            draft = events.draft(for: item)
        }
        guard var draft else { return }
        draft.prominentAlertPreference = settings.prominentAlertPreference(
            forEventID: eventPreferenceKey(for: item)
        )
        selectedItem = nil
        editingItemID = item.id
        editorDraft = draft
    }

    func beginNewEvent() {
        var draft = EventDraft()
        applyDefaults(to: &draft, calendarKeyword: nil)
        editingItemID = nil
        editorDraft = draft
    }

    /// Opens a new event on a specific day at a given hour (used by the Busy view
    /// to book a day- or night-time block).
    func beginNewEvent(on date: Date, startHour: Int) {
        var draft = EventDraft()
        let start = calendar.date(bySettingHour: startHour, minute: 0, second: 0, of: date)
            ?? calendar.startOfDay(for: date)
        draft.startDate = start
        draft.endDate = start.addingTimeInterval(TimeInterval(settings.defaultEventDurationMinutes * 60))
        applyDefaults(to: &draft, calendarKeyword: nil)
        editingItemID = nil
        editorDraft = draft
    }

    func beginNewTask() {
        var draft = EventDraft(kind: .task)
        applyDefaults(to: &draft, calendarKeyword: nil)
        editingItemID = nil
        editorDraft = draft
    }

    func saveAsTemplate(item: CalendarItem, named name: String) {
        let draft = item.provider == .google ? EventDraft(googleItem: item) : events.draft(for: item)
        guard let draft else { return }
        templates.save(name: name.nilIfEmpty ?? draft.title, draft: draft)
    }

    func goToToday() {
        selectedDate = calendar.startOfDay(for: .now)
    }

    func rescheduleAlerts() async {
        await reloadAgenda()
    }

    func setProminentAlertPreference(_ preference: ProminentAlertPreference, for calendar: CalendarInfo) {
        settings.setProminentAlertPreference(preference, forCalendarID: calendar.id)
        Task { await rescheduleAlerts() }
    }

    private func eventPreferenceKey(for item: CalendarItem) -> String {
        eventPreferenceKey(itemID: item.id, calendarID: item.calendarID)
    }

    private func eventPreferenceKey(itemID: String, calendarID: String?) -> String {
        "\(calendarID ?? "")|\(itemID)"
    }

    private func dayKey(_ date: Date) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(components.year ?? 0)-\(components.month ?? 0)-\(components.day ?? 0)"
    }
}
