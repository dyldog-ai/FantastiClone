#if os(macOS)
import SwiftUI

/// The menu bar mini window: NLP input, mini month, and the upcoming agenda —
/// Fantastical's beloved Mac menu bar app.
struct MiniWindowView: View {
    @Environment(AppModel.self) private var appModel

    var body: some View {
        @Bindable var appModel = appModel
        VStack(spacing: 10) {
            ParseInputBar()
            MiniMonthView(
                month: appModel.selectedDate.startOfMonth(appModel.calendar),
                selectedDate: $appModel.selectedDate,
                calendar: appModel.calendar,
                activity: { appModel.items(on: $0).count }
            )
            Divider()
            upNextList
            Divider()
            footer
        }
        .padding(12)
        .frame(width: 320)
        .task {
            await appModel.start()
        }
        .task(id: appModel.agendaReloadKey) {
            await appModel.reloadAgendaIfNeeded()
        }
    }

    private var upcomingDays: [DayAgenda] {
        let start = appModel.calendar.startOfDay(for: appModel.selectedDate)
        let interval = DateInterval(start: start, end: start.adding(days: 14, appModel.calendar))
        return appModel.agendaDays(in: interval).filter { !$0.items.isEmpty }.prefix(5).map { $0 }
    }

    private var upNextList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                if upcomingDays.isEmpty {
                    Text("No upcoming events")
                        .font(.akira(.callout))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 12)
                }
                ForEach(upcomingDays) { day in
                    Text(TimeFormatting.dayHeading(day.date, calendar: appModel.calendar))
                        .font(.akira(.caption))
                        .foregroundStyle(
                            appModel.calendar.isDateInToday(day.date) ? Color.fantastical : .secondary
                        )
                    ForEach(day.items.prefix(4)) { item in
                        EventRow(item: item) {
                            appModel.toggleCompletion(of: item)
                        }
                        .onTapGesture {
                            appModel.selectedItem = item
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: 260)
    }

    private var footer: some View {
        HStack {
            Button("Open FantastiClone") {
                NSApp.activate(ignoringOtherApps: true)
                for window in NSApp.windows where window.canBecomeMain {
                    window.makeKeyAndOrderFront(nil)
                }
            }
            .buttonStyle(.borderless)
            .font(.akira(.caption))
            Spacer()
            Button("Quit") {
                NSApp.terminate(nil)
            }
            .buttonStyle(.borderless)
            .font(.akira(.caption))
        }
    }
}

/// The menu bar icon with today's date, like Fantastical's.
struct MenuBarLabel: View {
    var body: some View {
        Image(systemName: "\(Calendar.current.component(.day, from: .now)).calendar")
    }
}
#endif
