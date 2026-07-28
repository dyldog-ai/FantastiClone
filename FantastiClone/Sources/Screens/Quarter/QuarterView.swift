import SwiftUI

/// Three months at a glance with activity dots — Fantastical's Quarter view.
struct QuarterView: View {
    @Environment(AppModel.self) private var appModel

    private var quarterStart: Date {
        let calendar = appModel.calendar
        let month = calendar.component(.month, from: appModel.selectedDate)
        let quarterFirstMonth = ((month - 1) / 3) * 3 + 1
        var components = calendar.dateComponents([.year], from: appModel.selectedDate)
        components.month = quarterFirstMonth
        components.day = 1
        return calendar.date(from: components) ?? appModel.selectedDate
    }

    var body: some View {
        @Bindable var appModel = appModel
        VStack(spacing: 0) {
            header
            Divider()
            HStack(alignment: .top, spacing: 24) {
                ForEach(0..<3, id: \.self) { offset in
                    MiniMonthView(
                        month: quarterStart.adding(months: offset, appModel.calendar),
                        selectedDate: $appModel.selectedDate,
                        calendar: appModel.calendar,
                        activity: { appModel.items(on: $0).count },
                        onSelect: { _ in appModel.viewKind = .day }
                    )
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(20)
            Spacer(minLength: 0)
        }
    }

    private var header: some View {
        let quarter = (appModel.calendar.component(.month, from: quarterStart) - 1) / 3 + 1
        let year = appModel.calendar.component(.year, from: quarterStart)
        return HStack {
            Button("Previous quarter", systemImage: "chevron.left") {
                appModel.selectedDate = appModel.selectedDate.adding(months: -3, appModel.calendar)
            }
            Spacer()
            Text("Q\(quarter) \(String(year))")
                .font(.akira(.headline))
            Spacer()
            Button("Next quarter", systemImage: "chevron.right") {
                appModel.selectedDate = appModel.selectedDate.adding(months: 3, appModel.calendar)
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
