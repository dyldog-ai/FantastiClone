import SwiftUI

/// Horizontally arranged all-day event chips shown at the top of an agenda day.
struct AllDayEventStrip: View {
    let items: [CalendarItem]
    var onSelect: (CalendarItem) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(items) { item in
                    Button {
                        onSelect(item)
                    } label: {
                        Text(item.title)
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                            .foregroundStyle(item.calendarColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(item.calendarColor.opacity(0.15), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        ItemContextMenu(item: item)
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }
}
