import Foundation

/// Persists calendar sets and tracks which one is active.
/// A `nil` active set means "All Calendars".
@MainActor
@Observable
final class CalendarSetsStore {
    private let defaults: UserDefaults
    private static let setsKey = "calendarSets"
    private static let activeKey = "activeCalendarSetID"
    private static let busySeededKey = "busySetSeeded"

    /// The dedicated set backing the Busy view. Persisted like any other set so
    /// it's editable from the Calendar Sets screen, but with a stable identity.
    static let busySetID = UUID(uuidString: "00000000-0000-0000-0000-0000000B0057")!

    private(set) var sets: [CalendarSet] = []
    var activeSetID: UUID? {
        didSet { defaults.set(activeSetID?.uuidString, forKey: Self.activeKey) }
    }

    var activeSet: CalendarSet? {
        sets.first { $0.id == activeSetID }
    }

    init(defaults: UserDefaults = .shared) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.setsKey),
           let decoded = try? JSONDecoder().decode([CalendarSet].self, from: data) {
            sets = decoded
        }
        if !sets.contains(where: { $0.id == Self.busySetID }) {
            sets.append(CalendarSet(id: Self.busySetID, name: "Busy"))
            persist()
        }
        if let idString = defaults.string(forKey: Self.activeKey) {
            activeSetID = UUID(uuidString: idString)
        }
    }

    /// The Busy view's calendar set.
    var busySet: CalendarSet {
        sets.first { $0.id == Self.busySetID } ?? CalendarSet(id: Self.busySetID, name: "Busy")
    }

    /// Populates the Busy set with all event calendars the first time calendars
    /// are available, so it shows something useful before the user customizes it.
    func seedBusySetIfNeeded(eventCalendarIDs: [String]) {
        guard !defaults.bool(forKey: Self.busySeededKey), !eventCalendarIDs.isEmpty,
              let index = sets.firstIndex(where: { $0.id == Self.busySetID }) else { return }
        sets[index].eventCalendarIDs = Set(eventCalendarIDs)
        defaults.set(true, forKey: Self.busySeededKey)
        persist()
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
        // The Busy set is a fixture of the Busy view and can't be deleted.
        guard id != Self.busySetID else { return }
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
