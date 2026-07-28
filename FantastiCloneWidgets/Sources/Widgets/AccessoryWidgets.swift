#if os(iOS)
import SwiftUI
import WidgetKit

/// Lock screen widgets: Up Next as rectangular/inline, and a day-number circular —
/// matching Fantastical's lock screen widget family.
struct AccessoryUpNextWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AccessoryUpNextWidget", provider: CalendarProvider()) { entry in
            AccessoryUpNextView(entry: entry)
                .widgetBackground()
        }
        .configurationDisplayName("Up Next")
        .description("Your next event on the lock screen.")
        .supportedFamilies([.accessoryRectangular, .accessoryInline, .accessoryCircular])
    }
}

struct AccessoryUpNextView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CalendarEntry

    private var next: WidgetItem? {
        entry.events.first
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            inline
        case .accessoryCircular:
            circular
        default:
            rectangular
        }
    }

    private var inline: some View {
        if let next {
            Text("\(next.timeText) \(next.title)")
        } else {
            Text("No events")
        }
    }

    private var circular: some View {
        VStack(spacing: -2) {
            Text(WidgetFormatters.weekdayNarrow.string(from: entry.date).uppercased())
                .font(.akira(size: 10))
            Text(WidgetFormatters.dayNumber.string(from: entry.date))
                .font(.akira(size: 20))
        }
    }

    @ViewBuilder private var rectangular: some View {
        if let next {
            VStack(alignment: .leading, spacing: 1) {
                Text("UP NEXT")
                    .font(.akira(size: 9))
                    .foregroundStyle(.secondary)
                Text(next.title)
                    .font(.akira(.headline))
                    .lineLimit(1)
                Text(next.timeText)
                    .font(.akira(.caption2))
                    .foregroundStyle(.secondary)
            }
        } else {
            Text("Nothing scheduled")
                .font(.akira(.caption))
        }
    }
}
#endif
