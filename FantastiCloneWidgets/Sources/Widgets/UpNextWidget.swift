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

    private var upcoming: [WidgetItem] {
        entry.events.filter { !$0.isAllDay }.isEmpty
            ? entry.events
            : entry.events.filter { !$0.isAllDay }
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
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color.fantastical)
                Spacer()
                if let weather = entry.weather {
                    Label(weather.high, systemImage: weather.symbolName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            ForEach(upcoming.prefix(family == .systemSmall ? 2 : 4)) { item in
                WidgetItemRow(item: item)
            }
            Spacer(minLength: 0)
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("UP NEXT")
                .font(.caption2.weight(.bold))
                .foregroundStyle(Color.fantastical)
            Spacer()
            Text("Nothing scheduled")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
