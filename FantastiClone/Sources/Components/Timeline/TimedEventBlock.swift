import SwiftUI

/// The colored rectangle representing one timed event in the Day/Week grid.
struct TimedEventBlock: View {
    let item: CalendarItem
    let onTap: () -> Void
    @State private var blockWidth: CGFloat = 0

    /// Week columns on iPhone are too narrow for Akira at caption size, so
    /// narrow blocks shrink the title and drop the start time.
    private var isCompact: Bool {
        blockWidth < 80
    }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title)
                    .font(isCompact ? .akira(size: 8.5) : .akira(.caption))
                    .allowsTightening(true)
                if !isCompact, let start = item.startDate {
                    Text(TimeFormatting.timeString(start))
                        .font(.akira(.caption2))
                        .opacity(0.85)
                }
            }
            .padding(.vertical, 4)
            .padding(.leading, isCompact ? 5 : 6)
            .padding(.trailing, isCompact ? 2 : 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { blockWidth = $0 }
            .background(item.calendarColor.opacity(0.22))
            .overlay(alignment: .leading) {
                Rectangle().fill(item.calendarColor).frame(width: 3)
            }
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .foregroundStyle(item.calendarColor)
        }
        .buttonStyle(.plain)
    }
}
