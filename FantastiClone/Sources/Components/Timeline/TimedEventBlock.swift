import SwiftUI

/// The colored rectangle representing one timed event in the Day/Week grid.
struct TimedEventBlock: View {
    let item: CalendarItem
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(2)
                if let start = item.startDate {
                    Text(TimeFormatting.timeString(start))
                        .font(.caption2)
                        .opacity(0.85)
                }
            }
            .padding(4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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
