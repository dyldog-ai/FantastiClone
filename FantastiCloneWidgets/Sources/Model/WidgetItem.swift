import Foundation

/// A calendar event or task snapshot rendered by the widgets.
struct WidgetItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let start: Date?
    let end: Date?
    let isAllDay: Bool
    let isTask: Bool
    let isCompleted: Bool
    let color: WidgetRGB
    let location: String?
    let conferenceURL: URL?

    var displayDate: Date? { start ?? end }

    var timeText: String {
        guard let start else { return "" }
        if isAllDay { return "all-day" }
        if isTask || end == nil || end == start {
            return WidgetFormatters.timeString(start)
        }
        return "\(WidgetFormatters.timeString(start)) – \(WidgetFormatters.timeString(end!))"
    }

    /// Time text prefixed with the day when the item isn't today, so an event
    /// tomorrow doesn't read as if it were today.
    func scheduleText(calendar: Calendar = .current) -> String {
        guard let day = displayDate else { return timeText }
        if calendar.isDateInToday(day) { return timeText }
        let heading = WidgetFormatters.dayHeading(day, calendar: calendar)
        let time = timeText
        return time.isEmpty ? heading : "\(heading) · \(time)"
    }

    /// A short form of `scheduleText` for the small widgets: start time only,
    /// with an abbreviated day ("Tomorrow", "Tue 8") when the item isn't today.
    func compactScheduleText(calendar: Calendar = .current) -> String {
        guard let start else { return "" }
        let time = isAllDay ? "" : WidgetFormatters.timeString(start)
        if calendar.isDateInToday(start) { return isAllDay ? "all-day" : time }
        let day = calendar.isDateInTomorrow(start)
            ? "Tomorrow"
            : WidgetFormatters.weekdayDay.string(from: start)
        return time.isEmpty ? day : "\(day) \(time)"
    }
}

/// A single day's weather for the weather-aware widgets.
struct WidgetWeather: Hashable, Sendable {
    let symbolName: String
    let high: String
    let low: String
}
