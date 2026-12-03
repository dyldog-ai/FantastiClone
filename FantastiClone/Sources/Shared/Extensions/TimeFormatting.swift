import Foundation

/// Cached formatters for the handful of date/time styles the app shows.
enum TimeFormatting {
    static let time: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter
    }()

    /// Hour-only labels for the timeline gutter: "9 AM", or "09" in 24-hour locales.
    static let hour: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("j")
        return formatter
    }()

    static let weekdayShort = DateFormatter.cached(format: "EEE")
    static let weekdayFull = DateFormatter.cached(format: "EEEE")
    static let dayNumber = DateFormatter.cached(format: "d")
    static let monthDay = DateFormatter.cached(format: "MMM d")
    static let monthFull = DateFormatter.cached(format: "MMMM")
    static let monthYear = DateFormatter.cached(format: "MMMM yyyy")

    static func timeString(_ date: Date) -> String {
        time.string(from: date)
    }

    static func timeRange(_ item: CalendarItem) -> String {
        guard let start = item.startDate else { return "" }
        if item.isAllDay { return "all-day" }
        if item.isTask || item.endDate == nil || item.endDate == start {
            return timeString(start)
        }
        return "\(timeString(start)) – \(timeString(item.endDate!))"
    }

    /// "Today", "Tomorrow", "Friday" or "Friday, Jun 12" style section headers.
    static func dayHeading(_ date: Date, calendar: Calendar = .current) -> String {
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInTomorrow(date) { return "Tomorrow" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        let formatter = DateFormatter()
        formatter.dateFormat = calendar.isDate(date, equalTo: .now, toGranularity: .year)
            ? "EEEE, MMM d" : "EEEE, MMM d, yyyy"
        return formatter.string(from: date)
    }
}
