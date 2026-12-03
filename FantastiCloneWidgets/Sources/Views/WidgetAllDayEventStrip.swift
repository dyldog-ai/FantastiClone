import SwiftUI
import WidgetKit

/// A single horizontal row of all-day event chips for an agenda day in a widget.
struct WidgetAllDayEventStrip: View {
    @Environment(\.widgetFamily) private var family
    let items: [WidgetItem]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items.prefix(family == .systemSmall ? 1 : 3)) { item in
                Text(item.title)
                    .font(family == .systemSmall ? .akira(size: 8.5) : .akira(.caption2))
                    .lineLimit(1)
                    .allowsTightening(true)
                    .foregroundStyle(item.color.color)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 3)
                    .background(item.color.color.opacity(0.15), in: Capsule())
            }
            Spacer(minLength: 0)
        }
    }
}
