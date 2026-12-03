import SwiftUI

/// The classic month grid with event pills in each day cell.
struct MonthView: View {
    @Environment(AppModel.self) private var appModel

    private var weeks: [[Date]] {
        let calendar = appModel.calendar
        let firstOfMonth = appModel.selectedDate.startOfMonth(calendar)
        let gridStart = firstOfMonth.startOfWeek(calendar)
        // Six rows always: keeps the layout stable across months.
        return (0..<6).map { week in
            (0..<7).map { day in
                gridStart.adding(days: week * 7 + day, calendar)
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            weekdayHeader
            Divider()
            monthGrid
        }
    }

    private var header: some View {
        HStack {
            Button("Previous month", systemImage: "chevron.left") {
                appModel.selectedDate = appModel.selectedDate.adding(months: -1, appModel.calendar)
            }
            Spacer()
            Text(TimeFormatting.monthYear.string(from: appModel.selectedDate))
                .font(.akira(.headline))
            Spacer()
            Button("Next month", systemImage: "chevron.right") {
                appModel.selectedDate = appModel.selectedDate.adding(months: 1, appModel.calendar)
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var weekdayHeader: some View {
        let symbols = appModel.calendar.shortStandaloneWeekdaySymbols
        let first = appModel.calendar.firstWeekday - 1
        let ordered = Array(symbols[first...] + symbols[..<first])
        return HStack(spacing: 0) {
            ForEach(ordered, id: \.self) { symbol in
                Text(symbol)
                    .font(.akira(.caption))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 4)
    }

    private var monthGrid: some View {
        GeometryReader { geometry in
            let rowHeight = geometry.size.height / 6
            VStack(spacing: 0) {
                ForEach(weeks.indices, id: \.self) { index in
                    weekRow(weeks[index])
                        .frame(height: rowHeight)
                }
            }
        }
    }

    private func weekRow(_ week: [Date]) -> some View {
        HStack(spacing: 0) {
            ForEach(week, id: \.self) { day in
                MonthDayCell(date: day)
            }
        }
        .overlay(alignment: .top) { Divider() }
    }
}

/// One cell in the month grid.
struct MonthDayCell: View {
    @Environment(AppModel.self) private var appModel
    @State private var cellWidth: CGFloat = 0
    let date: Date

    /// Akira Expanded is wide, so narrow cells (iPhone) drop event times and
    /// spend the space on titles instead.
    private var isCompact: Bool {
        cellWidth < 110
    }

    private var isCurrentMonth: Bool {
        appModel.calendar.isDate(date, equalTo: appModel.selectedDate, toGranularity: .month)
    }

    private var isToday: Bool {
        appModel.calendar.isDateInToday(date)
    }

    private var isSelected: Bool {
        date.isSameDay(as: appModel.selectedDate, appModel.calendar)
    }

    var body: some View {
        let items = appModel.items(on: date)
        VStack(alignment: .leading, spacing: 2) {
            dayNumber
            ForEach(items.prefix(3)) { item in
                eventPill(item)
            }
            if items.count > 3 {
                Text(isCompact ? "+\(items.count - 3)" : "+\(items.count - 3) more")
                    .font(.akira(size: 9))
                    .lineLimit(1)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 3)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(2)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { cellWidth = $0 }
        .background {
            if isSelected {
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.fantastical, lineWidth: 1.5)
                    .padding(1)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            appModel.selectedDate = date
        }
        .simultaneousGesture(
            TapGesture(count: 2).onEnded {
                appModel.selectedDate = date
                appModel.viewKind = .day
            }
        )
        .opacity(isCurrentMonth ? 1 : 0.35)
    }

    private var dayNumber: some View {
        Text(TimeFormatting.dayNumber.string(from: date))
            .font(.akira(.caption))
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(isToday ? .white : .primary)
            .padding(.horizontal, 4)
            .frame(minWidth: 20, minHeight: 20)
            .background {
                if isToday {
                    Capsule().fill(Color.fantastical)
                }
            }
    }

    private func eventPill(_ item: CalendarItem) -> some View {
        Button {
            appModel.selectedItem = item
        } label: {
            HStack(spacing: 3) {
                if item.isTask {
                    Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                        .font(.akira(size: 8))
                } else if !isCompact, !item.isAllDay, let start = item.startDate {
                    Text(TimeFormatting.timeString(start))
                        .font(.akira(size: 9))
                        .lineLimit(1)
                        .fixedSize()
                        .opacity(0.8)
                }
                Text(item.title)
                    .font(.akira(size: isCompact ? 8.5 : 10))
                    .lineLimit(isCompact ? 2 : 1)
                    .allowsTightening(true)
            }
            .padding(.horizontal, isCompact ? 3 : 4)
            .padding(.vertical, 1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(item.calendarColor.opacity(0.22), in: RoundedRectangle(cornerRadius: 3))
            .foregroundStyle(item.calendarColor)
        }
        .buttonStyle(.plain)
    }
}
