import SwiftUI

/// Full-day timeline for the selected date.
struct DayView: View {
    @Environment(AppModel.self) private var appModel

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            TimeGridView(dates: [appModel.selectedDate])
        }
    }

    private var header: some View {
        HStack {
            Button("Previous day", systemImage: "chevron.left") {
                appModel.selectedDate = appModel.selectedDate.adding(days: -1, appModel.calendar)
            }
            Spacer()
            VStack(spacing: 0) {
                Text(TimeFormatting.weekdayFull.string(from: appModel.selectedDate))
                    .font(.akira(.headline))
                    .foregroundStyle(
                        appModel.calendar.isDateInToday(appModel.selectedDate)
                            ? Color.fantastical : .primary
                    )
                Text(appModel.selectedDate.formatted(date: .long, time: .omitted))
                    .font(.akira(.caption))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Next day", systemImage: "chevron.right") {
                appModel.selectedDate = appModel.selectedDate.adding(days: 1, appModel.calendar)
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
