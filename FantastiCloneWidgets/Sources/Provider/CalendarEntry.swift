import WidgetKit

/// One timeline entry carrying everything the widgets need to render.
struct CalendarEntry: TimelineEntry, Sendable {
    let date: Date
    let events: [WidgetItem]
    let tasks: [WidgetItem]
    let weather: WidgetWeather?
    let hasAccess: Bool

    /// Events grouped by day for the agenda-style widgets.
    func eventsByDay(calendar: Calendar = .current) -> [(day: Date, items: [WidgetItem])] {
        let grouped = Dictionary(grouping: events) { item in
            calendar.startOfDay(for: item.displayDate ?? date)
        }
        return grouped
            .map { (day: $0.key, items: $0.value.sorted { ($0.start ?? .distantPast) < ($1.start ?? .distantPast) }) }
            .sorted { $0.day < $1.day }
    }

    var nextConferenceCall: WidgetItem? {
        events.first { $0.conferenceURL != nil && ($0.end ?? $0.start ?? .distantPast) >= date }
    }

    var incompleteTasks: [WidgetItem] {
        tasks.filter { !$0.isCompleted }
    }

    static func load(now: Date = .now) async -> CalendarEntry {
        let store = WidgetCalendarStore()
        let ids = WidgetDefaults.visibleCalendarIDs()
        let snapshot = await store.loadSnapshot(now: now, calendarIDs: ids)
        let weather = await WidgetWeatherLoader.today()
        return CalendarEntry(
            date: now,
            events: snapshot.events,
            tasks: snapshot.tasks,
            weather: weather,
            hasAccess: snapshot.hasAccess
        )
    }

    static let placeholder = CalendarEntry(
        date: .now,
        events: [
            WidgetItem(
                id: "1", title: "Team Standup", start: .now.addingTimeInterval(1800),
                end: .now.addingTimeInterval(3600), isAllDay: false, isTask: false,
                isCompleted: false, color: .fantastical, location: "Zoom",
                conferenceURL: URL(string: "https://zoom.us/j/123")
            ),
            WidgetItem(
                id: "2", title: "Design Review", start: .now.addingTimeInterval(7200),
                end: .now.addingTimeInterval(10800), isAllDay: false, isTask: false,
                isCompleted: false, color: WidgetRGB(red: 0.2, green: 0.5, blue: 0.9),
                location: nil, conferenceURL: nil
            ),
        ],
        tasks: [
            WidgetItem(
                id: "3", title: "Send invoice", start: .now, end: .now, isAllDay: true,
                isTask: true, isCompleted: false, color: WidgetRGB(red: 0.6, green: 0.3, blue: 0.8),
                location: nil, conferenceURL: nil
            ),
        ],
        weather: WidgetWeather(symbolName: "sun.max", high: "24°", low: "15°"),
        hasAccess: true
    )
}
