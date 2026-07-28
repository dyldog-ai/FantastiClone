import SwiftUI

/// Ported from the "Busy" app: a scrolling wall of upcoming days in rainbow
/// colors, each split into a day (before 5pm) and night column showing events
/// or a dashed "free" box. Tapping a column books a new event in that slot.
///
/// Busy reads from its own dedicated calendar set (see `AppModel.agendaFilterIDs`)
/// so it can show a different slice of calendars than the rest of the app.
struct BusyView: View {
    @Environment(AppModel.self) private var appModel

    private static let nightHour = 17
    private static let dayHour = 9
    private static let dayCount = 100
    private static let colors: [Color] = [.red, .orange, .yellow, .green, .blue, .indigo, .purple]

    private var days: [Date] {
        let today = appModel.calendar.startOfDay(for: .now)
        return (0..<Self.dayCount).map { today.adding(days: $0, appModel.calendar) }
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(days, id: \.self) { date in
                    dayRow(date)
                        .background(color(for: date))
                }
            }
        }
        .background(Color.black)
        // Busy's rainbow uses SwiftUI's system colors, which shift with the app's
        // light/dark theme. Pin light-mode resolution so it always renders the
        // original's vivid palette regardless of the rest of the app's appearance.
        .environment(\.colorScheme, .light)
        .task(id: appModel.google.stateToken) {
            appModel.seedBusySetIfNeeded()
        }
    }

    /// Each weekday has a fixed rainbow color: Monday red … Sunday purple.
    private func color(for date: Date) -> Color {
        Self.colors[(appModel.calendar.component(.weekday, from: date) + 5) % 7]
    }

    private func dayRow(_ date: Date) -> some View {
        let events = appModel.items(on: date).filter { $0.kind == .event }
        let dayEvents = events.filter(isDaytime)
        let nightEvents = events.filter { !isDaytime($0) }
        return VStack(spacing: 0) {
            Text(title(for: date))
                .fontWeight(.bold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 3)
                .foregroundStyle(.white)
                .background(Color.black.opacity(0.1))

            if events.isEmpty {
                periodButton(date: date, hour: Self.dayHour) {
                    EventCluster(events: [])
                }
            } else {
                HStack(spacing: 0) {
                    periodButton(date: date, hour: Self.dayHour) {
                        EventCluster(events: dayEvents)
                    }
                    periodButton(date: date, hour: Self.nightHour) {
                        EventCluster(events: nightEvents)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 100)
    }

    private func periodButton(
        date: Date, hour: Int, @ViewBuilder label: () -> some View
    ) -> some View {
        Button {
            appModel.beginNewEvent(on: date, startHour: hour)
        } label: {
            label().frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.plain)
        .highPriorityGesture(
            LongPressGesture(minimumDuration: 0.5).onEnded { _ in
                appModel.selectedDate = appModel.calendar.startOfDay(for: date)
                appModel.viewKind = .list
            }
        )
    }

    /// All-day events, and anything starting before 5pm, count as "day".
    private func isDaytime(_ item: CalendarItem) -> Bool {
        guard let start = item.startDate, !item.isAllDay else { return true }
        return appModel.calendar.component(.hour, from: start) < Self.nightHour
    }

    // MARK: - Titles

    /// "Monday", "Monday next week", or "2 weeks from Monday".
    private func title(for date: Date) -> String {
        let name = TimeFormatting.weekdayFull.string(from: date)
        switch weeksFromThisWeek(date) {
        case ..<1: return name
        case 1: return "\(name) next week"
        case let weeks: return "\(weeks) weeks from \(name)"
        }
    }

    private func weeksFromThisWeek(_ date: Date) -> Int {
        let calendar = appModel.calendar
        let start = Date.now.startOfWeek(calendar)
        let target = date.startOfWeek(calendar)
        let days = calendar.dateComponents([.day], from: start, to: target).day ?? 0
        return days / 7
    }
}

/// One column's worth of events, or a dashed "free" box when there are none.
private struct EventCluster: View {
    let events: [CalendarItem]

    var body: some View {
        if events.isEmpty {
            FreeBox()
        } else {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(events) { event in
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(timeText(event))
                            .font(.akira(.footnote))
                            .fontWeight(.semibold)
                        Text(event.title)
                            .fontWeight(.bold)
                    }
                }
            }
            .foregroundStyle(.black)
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func timeText(_ event: CalendarItem) -> String {
        guard let start = event.startDate, !event.isAllDay else { return "all-day" }
        return TimeFormatting.time.string(from: start)
    }
}

/// The dashed placeholder shown for a free day or half-day.
private struct FreeBox: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [5]))
                .foregroundStyle(.black.opacity(0.15))
            Text("Free")
                .fontWeight(.bold)
                .foregroundStyle(.black.opacity(0.4))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(8)
    }
}
