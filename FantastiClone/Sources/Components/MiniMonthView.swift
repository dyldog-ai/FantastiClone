import SwiftUI

/// A compact month grid used in the sidebar, quarter/year views, and mini window.
struct MiniMonthView: View {
    let month: Date
    @Binding var selectedDate: Date
    var calendar: Calendar = .current
    /// Optional per-day decoration: 0 = none, higher = busier (drawn as dots or heat).
    var activity: ((Date) -> Int)?
    var showsHeader = true
    var onSelect: ((Date) -> Void)?

    private var weeks: [[Date?]] {
        let firstOfMonth = month.startOfMonth(calendar)
        guard let range = calendar.range(of: .day, in: .month, for: firstOfMonth) else { return [] }
        let firstWeekday = calendar.component(.weekday, from: firstOfMonth)
        let leading = (firstWeekday - calendar.firstWeekday + 7) % 7
        var cells: [Date?] = Array(repeating: nil, count: leading)
        for day in range {
            cells.append(calendar.date(byAdding: .day, value: day - 1, to: firstOfMonth))
        }
        while cells.count % 7 != 0 {
            cells.append(nil)
        }
        return stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<$0 + 7]) }
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    var body: some View {
        VStack(spacing: 4) {
            if showsHeader {
                Text(TimeFormatting.monthYear.string(from: month))
                    .font(.akira(.subheadline))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 4)
            }
            weekdayHeader
            ForEach(weeks.indices, id: \.self) { index in
                weekRow(weeks[index])
            }
        }
    }

    private var weekdayHeader: some View {
        HStack(spacing: 0) {
            ForEach(weekdaySymbols.indices, id: \.self) { index in
                Text(weekdaySymbols[index])
                    .font(.akira(.caption2))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func weekRow(_ week: [Date?]) -> some View {
        HStack(spacing: 0) {
            ForEach(week.indices, id: \.self) { index in
                if let day = week[index] {
                    dayCell(day)
                } else {
                    Color.clear.frame(maxWidth: .infinity, minHeight: 22)
                }
            }
        }
    }

    private func dayCell(_ day: Date) -> some View {
        let isSelected = day.isSameDay(as: selectedDate, calendar)
        let isToday = calendar.isDateInToday(day)
        let count = activity?(day) ?? 0
        return Button {
            selectedDate = day
            onSelect?(day)
        } label: {
            VStack(spacing: 1) {
                Text(TimeFormatting.dayNumber.string(from: day))
                    .font(.akira(.caption))
                    .fontWeight(isToday ? .bold : .regular)
                    .foregroundStyle(dayForeground(isSelected: isSelected, isToday: isToday))
                    .frame(width: 22, height: 20)
                    .background {
                        if isSelected || isToday {
                            Circle().fill(isSelected ? Color.fantastical : Color.fantastical.opacity(isToday ? 0.15 : 0))
                        }
                    }
                Circle()
                    .fill(count > 0 ? Color.secondary.opacity(0.6) : .clear)
                    .frame(width: 3, height: 3)
            }
            .frame(maxWidth: .infinity, minHeight: 24)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func dayForeground(isSelected: Bool, isToday: Bool) -> Color {
        if isSelected { .white }
        else if isToday { .fantastical }
        else { .primary }
    }
}
