import Foundation
import SwiftUI

/// User preferences persisted in `UserDefaults`.
@MainActor
@Observable
final class SettingsStore {
    enum Appearance: String, CaseIterable, Identifiable {
        case system, light, dark
        var id: String { rawValue }

        var displayName: String { rawValue.capitalized }

        var colorScheme: ColorScheme? {
            switch self {
            case .system: nil
            case .light: .light
            case .dark: .dark
            }
        }
    }

    enum WeekStart: Int, CaseIterable, Identifiable {
        case system = 0
        case sunday = 1
        case monday = 2
        case saturday = 7
        var id: Int { rawValue }

        var displayName: String {
            switch self {
            case .system: "System Default"
            case .sunday: "Sunday"
            case .monday: "Monday"
            case .saturday: "Saturday"
            }
        }
    }

    private let defaults: UserDefaults

    var appearance: Appearance {
        didSet { defaults.set(appearance.rawValue, forKey: "appearance") }
    }

    var weekStart: WeekStart {
        didSet { defaults.set(weekStart.rawValue, forKey: "weekStart") }
    }

    var defaultEventDurationMinutes: Int {
        didSet { defaults.set(defaultEventDurationMinutes, forKey: "defaultEventDurationMinutes") }
    }

    var defaultCalendarID: String? {
        didSet { defaults.set(defaultCalendarID, forKey: "defaultCalendarID") }
    }

    var defaultReminderListID: String? {
        didSet { defaults.set(defaultReminderListID, forKey: "defaultReminderListID") }
    }

    var defaultAlertMinutesTimed: Int {
        didSet { defaults.set(defaultAlertMinutesTimed, forKey: "defaultAlertMinutesTimed") }
    }

    var showWeather: Bool {
        didSet { defaults.set(showWeather, forKey: "showWeather") }
    }

    var weatherCity: String {
        didSet { defaults.set(weatherCity, forKey: "weatherCity") }
    }

    var showWeekNumbers: Bool {
        didSet { defaults.set(showWeekNumbers, forKey: "showWeekNumbers") }
    }

    var showCompletedTasks: Bool {
        didSet { defaults.set(showCompletedTasks, forKey: "showCompletedTasks") }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        appearance = Appearance(rawValue: defaults.string(forKey: "appearance") ?? "") ?? .system
        weekStart = WeekStart(rawValue: defaults.integer(forKey: "weekStart")) ?? .system
        let duration = defaults.integer(forKey: "defaultEventDurationMinutes")
        defaultEventDurationMinutes = duration == 0 ? 60 : duration
        defaultCalendarID = defaults.string(forKey: "defaultCalendarID")
        defaultReminderListID = defaults.string(forKey: "defaultReminderListID")
        defaultAlertMinutesTimed = defaults.object(forKey: "defaultAlertMinutesTimed") as? Int ?? 10
        showWeather = defaults.object(forKey: "showWeather") as? Bool ?? true
        weatherCity = defaults.string(forKey: "weatherCity") ?? ""
        showWeekNumbers = defaults.bool(forKey: "showWeekNumbers")
        showCompletedTasks = defaults.object(forKey: "showCompletedTasks") as? Bool ?? true
    }

    /// A calendar configured with the user's chosen first weekday.
    var calendar: Calendar {
        var calendar = Calendar.current
        if weekStart != .system {
            calendar.firstWeekday = weekStart.rawValue
        }
        return calendar
    }
}
