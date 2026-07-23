import SwiftUI

/// The scrolling agenda grouped by day, with an overdue section pinned first.
struct AgendaListView: View {
    @Environment(AppModel.self) private var appModel

    private var agendaDays: [DayAgenda] {
        guard let interval = appModel.loadedInterval else { return [] }
        return appModel.agendaDays(in: interval)
    }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                overdueSection
                ForEach(agendaDays) { day in
                    daySection(day)
                }
            }
            .listStyle(.plain)
            .onAppear {
                scrollToSelection(proxy, animated: false)
            }
            .onChange(of: appModel.selectedDate) {
                scrollToSelection(proxy, animated: true)
            }
            .onChange(of: appModel.agendaVersion) {
                scrollToSelection(proxy, animated: false)
            }
        }
    }

    /// Scrolls to the selected day's section, or the nearest one after it.
    private func scrollToSelection(_ proxy: ScrollViewProxy, animated: Bool) {
        let selected = appModel.calendar.startOfDay(for: appModel.selectedDate)
        let target = agendaDays.first { $0.date >= selected }?.date ?? agendaDays.last?.date
        guard let target else { return }
        if animated {
            withAnimation {
                proxy.scrollTo(target, anchor: .top)
            }
        } else {
            proxy.scrollTo(target, anchor: .top)
        }
    }

    @ViewBuilder private var overdueSection: some View {
        if !appModel.overdueTasks.isEmpty {
            Section {
                ForEach(appModel.overdueTasks) { item in
                    itemRow(item)
                }
            } header: {
                Text("Overdue")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.fantastical)
            }
        }
    }

    private func daySection(_ day: DayAgenda) -> some View {
        Section {
            if day.items.isEmpty {
                Text("No events")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
            } else {
                ForEach(day.items) { item in
                    itemRow(item)
                }
            }
        } header: {
            dayHeader(day)
        }
        .id(day.date)
    }

    private func dayHeader(_ day: DayAgenda) -> some View {
        HStack {
            Text(TimeFormatting.dayHeading(day.date, calendar: appModel.calendar))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(
                    appModel.calendar.isDateInToday(day.date) ? Color.fantastical : .primary
                )
            Spacer()
            if appModel.settings.showWeather,
               let weather = appModel.weather.weather(on: day.date, calendar: appModel.calendar) {
                HStack(spacing: 3) {
                    Image(systemName: weather.symbolName)
                    Text("\(weather.highText) / \(weather.lowText)")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }

    private func itemRow(_ item: CalendarItem) -> some View {
        EventRow(item: item) {
            appModel.toggleCompletion(of: item)
        }
        .onTapGesture {
            appModel.selectedItem = item
        }
        .contextMenu {
            ItemContextMenu(item: item)
        }
    }
}
