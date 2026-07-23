import Foundation

/// Reads the settings and active calendar set the main app writes to the shared
/// app group, so widgets honor the same preferences.
enum WidgetDefaults {
    // UserDefaults is thread-safe despite not being marked Sendable.
    nonisolated(unsafe) static let defaults =
        UserDefaults(suiteName: "group.com.dylanelliott.FantastiClone") ?? .standard

    /// The calendar IDs to show, or `nil` for all calendars.
    static func visibleCalendarIDs() -> Set<String>? {
        guard let idString = defaults.string(forKey: "activeCalendarSetID"),
              let data = defaults.data(forKey: "calendarSets"),
              let sets = try? JSONDecoder().decode([StoredCalendarSet].self, from: data),
              let active = sets.first(where: { $0.id.uuidString == idString })
        else { return nil }
        return active.eventCalendarIDs.union(active.reminderListIDs)
    }

    static var showWeather: Bool {
        defaults.object(forKey: "showWeather") as? Bool ?? true
    }

    static var weatherCity: String {
        (defaults.string(forKey: "weatherCity") ?? "").trimmingCharacters(in: .whitespaces)
    }

    static var showCompletedTasks: Bool {
        defaults.object(forKey: "showCompletedTasks") as? Bool ?? true
    }

    /// Mirrors `CalendarSet` from the app for decoding shared data.
    private struct StoredCalendarSet: Decodable {
        let id: UUID
        let name: String
        let eventCalendarIDs: Set<String>
        let reminderListIDs: Set<String>
    }
}
