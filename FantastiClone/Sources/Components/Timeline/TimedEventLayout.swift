import Foundation

/// Pure layout: assigns overlapping timed events to side-by-side columns,
/// the way calendar day views render conflicts.
enum TimedEventLayout {
    struct Placement: Hashable {
        let item: CalendarItem
        let column: Int
        let columnCount: Int
    }

    static func placements(for items: [CalendarItem]) -> [Placement] {
        let sorted = items
            .filter { $0.startDate != nil && !$0.isAllDay }
            .sorted { ($0.startDate ?? .distantPast, $0.title) < ($1.startDate ?? .distantPast, $1.title) }
        guard !sorted.isEmpty else { return [] }

        var placements: [Placement] = []
        // A cluster is a maximal run of transitively-overlapping events; every
        // member is drawn at 1/columnCount width.
        var cluster: [(item: CalendarItem, column: Int)] = []
        var columnEnds: [Date] = []
        var clusterEnd = Date.distantPast

        func flushCluster() {
            let count = columnEnds.count
            placements += cluster.map { Placement(item: $0.item, column: $0.column, columnCount: count) }
            cluster.removeAll()
            columnEnds.removeAll()
        }

        for item in sorted {
            let start = item.startDate ?? .distantPast
            let end = effectiveEnd(of: item)
            if !cluster.isEmpty, start >= clusterEnd {
                flushCluster()
            }
            var column = columnEnds.firstIndex { $0 <= start }
            if column == nil {
                columnEnds.append(end)
                column = columnEnds.count - 1
            } else {
                columnEnds[column!] = end
            }
            cluster.append((item, column!))
            clusterEnd = max(clusterEnd, end)
        }
        flushCluster()
        return placements
    }

    /// Events shorter than 30 minutes still occupy a readable slot.
    static func effectiveEnd(of item: CalendarItem) -> Date {
        guard let start = item.startDate else { return .distantPast }
        let minimumEnd = start.addingTimeInterval(30 * 60)
        return max(item.endDate ?? minimumEnd, minimumEnd)
    }
}
