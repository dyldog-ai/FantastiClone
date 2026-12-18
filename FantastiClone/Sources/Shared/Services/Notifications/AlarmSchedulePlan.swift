import Foundation

/// Works out how to bring the system's alarms in line with the alerts the
/// agenda currently wants.
///
/// AlarmKit alarm IDs are random UUIDs, so the app keeps a map of alert
/// identifier → alarm ID. Any alarm the system holds that the map doesn't
/// account for is an orphan: nothing would ever cancel it, so it fires for
/// events that may have moved or been deleted. The plan cancels those too.
struct AlarmSchedulePlan: Equatable {
    /// Tracked alarms to leave in place, keyed by alert identifier.
    let kept: [String: UUID]
    /// Alarms to cancel: superseded, expired, or untracked.
    let cancelled: Set<UUID>
    /// Alert identifiers that need a new alarm, in the order given.
    let toSchedule: [String]

    /// - Parameters:
    ///   - desired: Identifiers of the alerts that should be scheduled.
    ///   - tracked: The alert identifier → alarm ID map saved last time.
    ///   - live: Every alarm the system currently holds for this app, or `nil`
    ///     when that list is unavailable (tracked alarms are then trusted).
    init(desired: [String], tracked: [String: UUID], live: Set<UUID>?) {
        let desiredSet = Set(desired)
        let kept = tracked.filter { identifier, alarmID in
            desiredSet.contains(identifier) && (live?.contains(alarmID) ?? true)
        }
        let keptIDs = Set(kept.values)

        self.kept = kept
        cancelled = Set(tracked.values).union(live ?? []).subtracting(keptIDs)
        toSchedule = desired.filter { kept[$0] == nil }
    }
}
