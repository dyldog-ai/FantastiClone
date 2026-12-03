import Foundation

/// Date/time formatting shared across the widgets.
enum WidgetFormatters {
    static let time: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter
    }()

    static let weekdayShort = formatter("EEE")
    static let dayNumber = formatter("d")
    static let monthYear = formatter("MMMM yyyy")
    static let weekdayNarrow = formatter("EEEEE")
    static let weekdayDay = formatter("EEE d")

    static func formatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = format
        return formatter
    }

    static func timeString(_ date: Date) -> String {
        time.string(from: date)
    }

    static func dayHeading(_ date: Date, calendar: Calendar = .current) -> String {
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInTomorrow(date) { return "Tomorrow" }
        return formatter("EEE, MMM d").string(from: date)
    }
}
