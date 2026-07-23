import Foundation

/// Persists calendar sets and tracks which one is active.
/// A `nil` active set means "All Calendars".
@MainActor
@Observable
final class CalendarSetsStore {
    private let defaults: UserDefaults
    private static let setsKey = "calendarSets"
    private static let activeKey = "activeCalendarSetID"

    private(set) var sets: [CalendarSet] = []
    var activeSetID: UUID? {
        didSet { defaults.set(activeSetID?.uuidString, forKey: Self.activeKey) }
    }

    var activeSet: CalendarSet? {
        sets.first { $0.id == activeSetID }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.setsKey),
           let decoded = try? JSONDecoder().decode([CalendarSet].self, from: data) {
            sets = decoded
        }
        if let idString = defaults.string(forKey: Self.activeKey) {
            activeSetID = UUID(uuidString: idString)
        }
    }

    func add(_ set: CalendarSet) {
        sets.append(set)
        persist()
    }

    func update(_ set: CalendarSet) {
        guard let index = sets.firstIndex(where: { $0.id == set.id }) else { return }
        sets[index] = set
        persist()
    }

    func remove(id: UUID) {
        sets.removeAll { $0.id == id }
        if activeSetID == id {
            activeSetID = nil
        }
        persist()
    }

    /// The calendar IDs to show, or `nil` to show everything.
    func visibleCalendarIDs() -> Set<String>? {
        activeSet?.allIDs
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(sets) {
            defaults.set(data, forKey: Self.setsKey)
        }
    }
}
