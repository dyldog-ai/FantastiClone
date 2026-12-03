import SwiftUI
import WidgetKit

/// A mini month grid highlighting today and days with events.
struct MonthWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MonthWidget", provider: CalendarProvider()) { entry in
            MonthWidgetView(entry: entry)
                .widgetBackground()
        }
        .configurationDisplayName("Calendar")
        .description("A month at a glance with your busy days marked.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct MonthWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CalendarEntry

    private let calendar = Calendar.current

    private var busyDays: Set<Date> {
        Set(entry.events.compactMap { $0.displayDate.map { calendar.startOfDay(for: $0) } })
    }

    var body: some View {
        if family == .systemSmall {
            small
        } else {
            HStack(alignment: .top, spacing: 12) {
                monthGrid
                    .frame(maxWidth: family == .systemLarge ? 260 : .infinity)
                if family != .systemSmall {
                    sideList
                }
            }
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(WidgetFormatters.monthYear.string(from: entry.date))
                .font(.akira(.caption2))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(Color.fantastical)
            monthGrid
        }
    }

    private var monthGrid: some View {
        let weeks = monthWeeks(for: entry.date)
        return VStack(spacing: 2) {
            HStack(spacing: 0) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.akira(size: 8))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(weeks.indices, id: \.self) { index in
                HStack(spacing: 0) {
                    ForEach(weeks[index].indices, id: \.self) { dayIndex in
                        dayCell(weeks[index][dayIndex])
                    }
                }
            }
        }
    }

    @ViewBuilder private func dayCell(_ day: Date?) -> some View {
        if let day {
            let isToday = calendar.isDateInToday(day)
            let isBusy = busyDays.contains(calendar.startOfDay(for: day))
            VStack(spacing: 1) {
                Text(WidgetFormatters.dayNumber.string(from: day))
                    .font(.akira(size: family == .systemSmall ? 8.5 : 10))
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundStyle(isToday ? .white : .primary)
                    .padding(.horizontal, 2)
                    .frame(minWidth: 16, minHeight: 16)
                    .background { if isToday { Capsule().fill(Color.fantastical) } }
                Circle()
                    .fill(isBusy && !isToday ? Color.fantastical.opacity(0.7) : .clear)
                    .frame(width: 3, height: 3)
            }
            .frame(maxWidth: .infinity)
        } else {
            Color.clear.frame(maxWidth: .infinity, minHeight: 20)
        }
    }

    private var sideList: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("UP NEXT")
                .font(.akira(.caption2))
                .foregroundStyle(Color.fantastical)
            if entry.events.isEmpty {
                Text("Nothing scheduled")
                    .font(.akira(.caption2))
                    .foregroundStyle(.secondary)
            }
            ForEach(entry.events.prefix(family == .systemLarge ? 6 : 3)) { item in
                WidgetItemRow(item: item, showsDay: true, forcesCompact: family == .systemMedium)
            }
            Spacer(minLength: 0)
        }
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    private func monthWeeks(for date: Date) -> [[Date?]] {
        let firstOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
        guard let range = calendar.range(of: .day, in: .month, for: firstOfMonth) else { return [] }
        let firstWeekday = calendar.component(.weekday, from: firstOfMonth)
        let leading = (firstWeekday - calendar.firstWeekday + 7) % 7
        var cells: [Date?] = Array(repeating: nil, count: leading)
        for day in range {
            cells.append(calendar.date(byAdding: .day, value: day - 1, to: firstOfMonth))
        }
        while cells.count % 7 != 0 { cells.append(nil) }
        return stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<$0 + 7]) }
    }
}
