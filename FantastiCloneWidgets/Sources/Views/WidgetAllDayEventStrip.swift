import SwiftUI

/// A single horizontal row of all-day event chips for an agenda day in a widget.
struct WidgetAllDayEventStrip: View {
    let items: [WidgetItem]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items.prefix(3)) { item in
                Text(item.title)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
                    .foregroundStyle(item.color.color)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 3)
                    .background(item.color.color.opacity(0.15), in: Capsule())
            }
            Spacer(minLength: 0)
        }
    }
}
