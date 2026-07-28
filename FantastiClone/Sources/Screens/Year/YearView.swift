import SwiftUI

/// Twelve mini months; tapping a day jumps to it.
struct YearView: View {
    @Environment(AppModel.self) private var appModel

    private var yearStart: Date {
        var components = appModel.calendar.dateComponents([.year], from: appModel.selectedDate)
        components.month = 1
        components.day = 1
        return appModel.calendar.date(from: components) ?? appModel.selectedDate
    }

    private let columns = [GridItem(.adaptive(minimum: 180, maximum: 260), spacing: 20)]

    var body: some View {
        @Bindable var appModel = appModel
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                LazyVGrid(columns: columns, spacing: 24) {
                    ForEach(0..<12, id: \.self) { offset in
                        MiniMonthView(
                            month: yearStart.adding(months: offset, appModel.calendar),
                            selectedDate: $appModel.selectedDate,
                            calendar: appModel.calendar,
                            activity: { appModel.items(on: $0).count },
                            onSelect: { _ in appModel.viewKind = .month }
                        )
                    }
                }
                .padding(20)
            }
        }
    }

    private var header: some View {
        HStack {
            Button("Previous year", systemImage: "chevron.left") {
                appModel.selectedDate = appModel.calendar.date(
                    byAdding: .year, value: -1, to: appModel.selectedDate
                ) ?? appModel.selectedDate
            }
            Spacer()
            Text(String(appModel.calendar.component(.year, from: appModel.selectedDate)))
                .font(.akira(.headline))
            Spacer()
            Button("Next year", systemImage: "chevron.right") {
                appModel.selectedDate = appModel.calendar.date(
                    byAdding: .year, value: 1, to: appModel.selectedDate
                ) ?? appModel.selectedDate
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
