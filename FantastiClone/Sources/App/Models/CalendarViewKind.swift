import Foundation

/// The available main views, matching Fantastical's DayTicker/Day/Week/Month/Quarter/Year.
enum CalendarViewKind: String, CaseIterable, Identifiable {
    case list
    case day
    case week
    case month
    case quarter
    case year
    case busy

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .list: "List"
        case .day: "Day"
        case .week: "Week"
        case .month: "Month"
        case .quarter: "Quarter"
        case .year: "Year"
        case .busy: "Busy"
        }
    }

    var symbolName: String {
        switch self {
        case .list: "list.bullet.below.rectangle"
        case .day: "calendar.day.timeline.left"
        case .week: "rectangle.split.3x1"
        case .month: "calendar"
        case .quarter: "rectangle.split.3x3"
        case .year: "square.grid.4x3.fill"
        case .busy: "rainbow"
        }
    }

    /// Keyboard shortcut digit (⌘1…⌘7), as in Fantastical.
    var shortcutDigit: Character {
        switch self {
        case .list: "1"
        case .day: "2"
        case .week: "3"
        case .month: "4"
        case .quarter: "5"
        case .year: "6"
        case .busy: "7"
        }
    }
}
