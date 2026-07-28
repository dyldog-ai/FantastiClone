import SwiftUI
import WidgetKit

/// The next event or two, plus a weather glance — Fantastical's Up Next.
struct UpNextWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "UpNextWidget", provider: CalendarProvider()) { entry in
            UpNextWidgetView(entry: entry)
                .widgetBackground()
        }
        .configurationDisplayName("Up Next")
        .description("Your next events at a glance.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct UpNextWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CalendarEntry

    /// All upcoming events in order, including all-day ones.
    private var upcoming: [WidgetItem] {
        entry.events
    }

    private var allDayEvents: [WidgetItem] {
        upcoming.filter { $0.isAllDay && !$0.isTask && Calendar.current.isDateInToday($0.displayDate ?? .distantPast) }
    }

    private var timedUpcoming: [WidgetItem] {
        upcoming.filter { !allDayEvents.contains($0) }
    }

    private var maxTimedItems: Int {
        let maximum = family == .systemSmall ? 2 : 4
        return max(0, maximum - allDayEvents.count)
    }

    var body: some View {
        if !entry.hasAccess {
            WidgetNoAccessView()
        } else if upcoming.isEmpty {
            emptyState
        } else {
            content
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("UP NEXT")
                    .font(.akira(.caption2))
                    .foregroundStyle(Color.fantastical)
                Spacer()
                if let weather = entry.weather {
                    Label(weather.high, systemImage: weather.symbolName)
                        .font(.akira(.caption2))
                        .foregroundStyle(.secondary)
                }
            }
            if !allDayEvents.isEmpty {
                WidgetAllDayEventStrip(items: allDayEvents)
            }
            ForEach(timedUpcoming.prefix(maxTimedItems)) { item in
                WidgetItemRow(item: item, showsDay: true)
            }
            Spacer(minLength: 0)
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("UP NEXT")
                .font(.akira(.caption2))
                .foregroundStyle(Color.fantastical)
            Spacer()
            Text("Nothing scheduled")
                .font(.akira(.caption))
                .foregroundStyle(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
