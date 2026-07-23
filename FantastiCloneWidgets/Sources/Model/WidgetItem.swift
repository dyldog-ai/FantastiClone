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
}

/// A single day's weather for the weather-aware widgets.
struct WidgetWeather: Hashable, Sendable {
    let symbolName: String
    let high: String
    let low: String
}
