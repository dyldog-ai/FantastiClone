import WidgetKit

/// Shared timeline provider: loads one entry and asks the system to refresh in
/// 15 minutes (or sooner when the next event starts).
struct CalendarProvider: TimelineProvider {
    func placeholder(in context: Context) -> CalendarEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (CalendarEntry) -> Void) {
        if context.isPreview {
            completion(.placeholder)
            return
        }
        Task {
            completion(await CalendarEntry.load())
        }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<CalendarEntry>) -> Void) {
        Task {
            let entry = await CalendarEntry.load()
            completion(Timeline(entries: [entry], policy: .after(nextRefresh(after: entry))))
        }
    }

    private func nextRefresh(after entry: CalendarEntry) -> Date {
        let inFifteen = entry.date.addingTimeInterval(15 * 60)
        let nextBoundary = entry.events
            .compactMap(\.start)
            .filter { $0 > entry.date }
            .min()
        guard let nextBoundary else { return inFifteen }
        return min(inFifteen, nextBoundary)
    }
}
