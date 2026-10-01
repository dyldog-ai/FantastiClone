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

    /// The app-wide default. Calendar and event preferences can override this.
    var usesProminentAlerts: Bool {
        didSet { defaults.set(usesProminentAlerts, forKey: "usesProminentAlerts") }
    }

    var showWeather: Bool {
        didSet { defaults.set(showWeather, forKey: "showWeather") }
    }

    var weatherCity: String {
        didSet { defaults.set(weatherCity, forKey: "weatherCity") }
    }

    /// Preferred external app for event locations.
    var mapApplication: MapApplication {
        didSet { defaults.set(mapApplication.rawValue, forKey: "mapApplication") }
    }

    var showWeekNumbers: Bool {
        didSet { defaults.set(showWeekNumbers, forKey: "showWeekNumbers") }
    }

    var showCompletedTasks: Bool {
        didSet { defaults.set(showCompletedTasks, forKey: "showCompletedTasks") }
    }

    var lastSelectedCalendarView: CalendarViewKind {
        didSet { defaults.set(lastSelectedCalendarView.rawValue, forKey: "lastSelectedCalendarView") }
    }

    private var calendarProminentAlertPreferences: [String: ProminentAlertPreference]
    private var eventProminentAlertPreferences: [String: ProminentAlertPreference]

    init(defaults: UserDefaults = .shared) {
        self.defaults = defaults
        appearance = Appearance(rawValue: defaults.string(forKey: "appearance") ?? "") ?? .system
        weekStart = WeekStart(rawValue: defaults.integer(forKey: "weekStart")) ?? .system
        let duration = defaults.integer(forKey: "defaultEventDurationMinutes")
        defaultEventDurationMinutes = duration == 0 ? 60 : duration
        defaultCalendarID = defaults.string(forKey: "defaultCalendarID")
        defaultReminderListID = defaults.string(forKey: "defaultReminderListID")
        defaultAlertMinutesTimed = defaults.object(forKey: "defaultAlertMinutesTimed") as? Int ?? 10
        usesProminentAlerts = defaults.object(forKey: "usesProminentAlerts") as? Bool ?? true
        calendarProminentAlertPreferences = Self.preferences(
            forKey: "calendarProminentAlertPreferences", defaults: defaults
        )
        eventProminentAlertPreferences = Self.preferences(
            forKey: "eventProminentAlertPreferences", defaults: defaults
        )
        showWeather = defaults.object(forKey: "showWeather") as? Bool ?? true
        weatherCity = defaults.string(forKey: "weatherCity") ?? ""
        mapApplication = MapApplication(rawValue: defaults.string(forKey: "mapApplication") ?? "") ?? .appleMaps
        showWeekNumbers = defaults.bool(forKey: "showWeekNumbers")
        showCompletedTasks = defaults.object(forKey: "showCompletedTasks") as? Bool ?? true
        lastSelectedCalendarView = CalendarViewKind(
            rawValue: defaults.string(forKey: "lastSelectedCalendarView") ?? ""
        ) ?? .list
    }

    func prominentAlertPreference(forCalendarID calendarID: String) -> ProminentAlertPreference {
        calendarProminentAlertPreferences[calendarID] ?? .inherit
    }

    func setProminentAlertPreference(_ preference: ProminentAlertPreference, forCalendarID calendarID: String) {
        calendarProminentAlertPreferences[calendarID] = preference
        save(calendarProminentAlertPreferences, forKey: "calendarProminentAlertPreferences")
    }

    func prominentAlertPreference(forEventID eventID: String) -> ProminentAlertPreference {
        eventProminentAlertPreferences[eventID] ?? .inherit
    }

    func setProminentAlertPreference(_ preference: ProminentAlertPreference, forEventID eventID: String) {
        if preference == .inherit {
            eventProminentAlertPreferences.removeValue(forKey: eventID)
        } else {
            eventProminentAlertPreferences[eventID] = preference
        }
        save(eventProminentAlertPreferences, forKey: "eventProminentAlertPreferences")
    }

    func removeProminentAlertPreference(forEventID eventID: String) {
        eventProminentAlertPreferences.removeValue(forKey: eventID)
        save(eventProminentAlertPreferences, forKey: "eventProminentAlertPreferences")
    }

    func defaultProminentAlertPreference(forCalendarID calendarID: String?) -> ProminentAlertPreference {
        guard let calendarID else { return appWideProminentAlertPreference }
        switch prominentAlertPreference(forCalendarID: calendarID) {
        case .inherit: return appWideProminentAlertPreference
        case let preference: return preference
        }
    }

    func usesProminentAlerts(for event: CalendarItem) -> Bool {
        switch prominentAlertPreference(forEventID: eventPreferenceKey(for: event)) {
        case .enabled: return true
        case .disabled: return false
        case .inherit:
            return defaultProminentAlertPreference(forCalendarID: event.calendarID) == .enabled
        }
    }

    private var appWideProminentAlertPreference: ProminentAlertPreference {
        usesProminentAlerts ? .enabled : .disabled
    }

    private func eventPreferenceKey(for event: CalendarItem) -> String {
        "\(event.calendarID)|\(event.id)"
    }

    private static func preferences(forKey key: String, defaults: UserDefaults) -> [String: ProminentAlertPreference] {
        guard let data = defaults.data(forKey: key) else { return [:] }
        return (try? JSONDecoder().decode([String: ProminentAlertPreference].self, from: data)) ?? [:]
    }

    private func save(_ preferences: [String: ProminentAlertPreference], forKey key: String) {
        defaults.set(try? JSONEncoder().encode(preferences), forKey: key)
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
