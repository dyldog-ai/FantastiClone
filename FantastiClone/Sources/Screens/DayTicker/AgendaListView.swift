import SwiftUI

/// The scrolling agenda grouped by day, with an overdue section pinned first.
struct AgendaListView: View {
    @Environment(AppModel.self) private var appModel

    /// Set true just before a programmatic scroll so the resulting selection
    /// change doesn't bounce the list back while the user is scrolling.
    @State private var suppressAutoScroll = false
    /// Ignore scroll-tracking briefly after a programmatic scroll so mid-flight
    /// animation frames don't hijack the selected day.
    @State private var lastProgrammaticScroll = Date.distantPast

    private static let coordinateSpace = "agenda"

    private var agendaDays: [DayAgenda] {
        guard let interval = appModel.loadedInterval else { return [] }
        return appModel.agendaDays(in: interval)
    }
    
    private let spacing: CGFloat = 12

    var body: some View {
        ScrollViewReader { proxy in
            List {
                overdueSection
                ForEach(agendaDays) { day in
                    daySection(day)
                }
            }
            .listStyle(.plain)
            .environment(\.defaultMinListRowHeight, 0)
            #if os(iOS)
            .listSectionSpacing(0)
            .listRowSpacing(spacing)
            #endif
            .listSectionSeparator(.hidden)
            .coordinateSpace(name: Self.coordinateSpace)
            .onPreferenceChange(DayHeaderOffsetKey.self) { offsets in
                syncSelectionToScroll(offsets)
            }
            .onAppear {
                scrollToSelection(proxy, animated: false)
            }
            .onChange(of: appModel.selectedDate) {
                guard !suppressAutoScroll else {
                    suppressAutoScroll = false
                    return
                }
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
        lastProgrammaticScroll = .now
        if animated {
            withAnimation {
                proxy.scrollTo(target, anchor: .top)
            }
        } else {
            proxy.scrollTo(target, anchor: .top)
        }
    }

    /// Picks the day whose header sits at the top of the viewport and makes it
    /// the selection, so the day ticker scrolls in step with the agenda.
    private func syncSelectionToScroll(_ offsets: [Date: CGFloat]) {
        guard Date.now.timeIntervalSince(lastProgrammaticScroll) > 0.4 else { return }
        let threshold: CGFloat = 8
        // The last header at or above the top edge, else the topmost visible one.
        let topDay = offsets.filter { $0.value <= threshold }.max { $0.value < $1.value }?.key
            ?? offsets.min { $0.value < $1.value }?.key
        guard let topDay, topDay != appModel.calendar.startOfDay(for: appModel.selectedDate) else { return }
        suppressAutoScroll = true
        appModel.selectedDate = topDay
    }

    @ViewBuilder private var overdueSection: some View {
        if !appModel.overdueTasks.isEmpty {
            Section {
                ForEach(appModel.overdueTasks) { item in
                    itemRow(item)
                }
            } header: {
                Text("Overdue")
                    .font(.akira(.subheadline))
                    .foregroundStyle(Color.fantastical)
            }
        }
    }

    private func daySection(_ day: DayAgenda) -> some View {
        let allDayEvents = day.items.filter { $0.kind == .event && $0.isAllDay }
        let agendaItems = day.items.filter { !($0.kind == .event && $0.isAllDay) }
        return Section {
            if !allDayEvents.isEmpty {
                AllDayEventStrip(items: allDayEvents) { item in
                    appModel.selectedItem = item
                }
                .listRowInsets(.init(top: 0, leading: spacing, bottom: 0, trailing: spacing))
                .listRowSeparator(.hidden)
            }
            if agendaItems.isEmpty, allDayEvents.isEmpty {
                Text("No events")
                    .font(.akira(.callout))
                    .foregroundStyle(.tertiary)
                    .listRowSeparator(.hidden)
            } else {
                ForEach(agendaItems) { item in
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
                .font(.akira(.caption))
                .foregroundStyle(
                    appModel.calendar.isDateInToday(day.date) ? Color.fantastical : .secondary
                )
                .background {
                    GeometryReader { geometry in
                        Color.clear.preference(
                            key: DayHeaderOffsetKey.self,
                            value: [day.date: geometry.frame(in: .named(Self.coordinateSpace)).minY]
                        )
                    }
                }
            Spacer()
            if appModel.settings.showWeather,
               let weather = appModel.weather.weather(on: day.date, calendar: appModel.calendar) {
                HStack(spacing: 3) {
                    Image(systemName: weather.symbolName)
                    Text("\(weather.highText) / \(weather.lowText)")
                }
                .font(.akira(.caption))
                .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity)
        .background(.thinMaterial)
        .listRowInsets(.init())
        .padding(.vertical, spacing)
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
        .listRowInsets(.init(top: 0, leading: spacing, bottom: 0, trailing: spacing))
        .listRowSeparator(.hidden)
    }
}

/// Reports each day header's vertical offset within the agenda list so the view
/// can tell which day is currently scrolled to the top.
private struct DayHeaderOffsetKey: PreferenceKey {
    static let defaultValue: [Date: CGFloat] = [:]

    static func reduce(value: inout [Date: CGFloat], nextValue: () -> [Date: CGFloat]) {
        value.merge(nextValue()) { _, new in new }
    }
}
