import SwiftUI

/// Seven-column week timeline.
struct WeekView: View {
    @Environment(AppModel.self) private var appModel

    private var weekDates: [Date] {
        let start = appModel.selectedDate.startOfWeek(appModel.calendar)
        return (0..<7).map { start.adding(days: $0, appModel.calendar) }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            TimeGridView(dates: weekDates)
        }
    }

    private var header: some View {
        HStack {
            Button("Previous week", systemImage: "chevron.left") {
                appModel.selectedDate = appModel.selectedDate.adding(days: -7, appModel.calendar)
            }
            Spacer()
            Text(weekTitle)
                .font(.akira(.headline))
            Spacer()
            Button("Next week", systemImage: "chevron.right") {
                appModel.selectedDate = appModel.selectedDate.adding(days: 7, appModel.calendar)
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var weekTitle: String {
        guard let first = weekDates.first, let last = weekDates.last else { return "" }
        let weekNumber = appModel.calendar.component(.weekOfYear, from: first)
        let range = "\(TimeFormatting.monthDay.string(from: first)) – \(TimeFormatting.monthDay.string(from: last))"
        return appModel.settings.showWeekNumbers ? "\(range)  ·  W\(weekNumber)" : range
    }
}
