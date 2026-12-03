import SwiftUI

/// A scrollable hour grid showing one or more day columns — the engine behind
/// the Day and Week views. Includes an all-day row, hour gutter, and the red
/// "now" indicator line.
struct TimeGridView: View {
    @Environment(AppModel.self) private var appModel
    let dates: [Date]

    private let hourHeight: CGFloat = 52
    private let gutterWidth: CGFloat = 48

    var body: some View {
        VStack(spacing: 0) {
            if dates.count > 1 {
                dayHeaderRow
            }
            allDayRow
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    grid
                }
                .onAppear {
                    proxy.scrollTo("hour-8", anchor: .top)
                }
            }
        }
    }

    // MARK: - Headers

    private var dayHeaderRow: some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: gutterWidth, height: 1)
            ForEach(dates, id: \.self) { date in
                dayHeader(date)
            }
        }
        .padding(.vertical, 4)
    }

    private func dayHeader(_ date: Date) -> some View {
        let isToday = appModel.calendar.isDateInToday(date)
        return VStack(spacing: 0) {
            Text(TimeFormatting.weekdayShort.string(from: date))
                .font(.akira(.caption2))
                .foregroundStyle(isToday ? Color.fantastical : .secondary)
            Text(TimeFormatting.dayNumber.string(from: date))
                .font(.akira(.headline))
                .foregroundStyle(isToday ? Color.fantastical : .primary)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            appModel.selectedDate = date
            appModel.viewKind = .day
        }
    }

    private var allDayRow: some View {
        HStack(alignment: .top, spacing: 0) {
            Text("all-day")
                .font(.akira(size: 9))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(.secondary)
                .frame(width: gutterWidth, alignment: .trailing)
                .padding(.trailing, 4)
            ForEach(dates, id: \.self) { date in
                allDayCell(date)
            }
        }
        .padding(.vertical, 2)
    }

    private func allDayCell(_ date: Date) -> some View {
        let allDayItems = appModel.items(on: date).filter { $0.isAllDay || $0.isTask }
        return VStack(spacing: 2) {
            ForEach(allDayItems.prefix(3)) { item in
                allDayChip(item)
            }
            if allDayItems.count > 3 {
                Text("+\(allDayItems.count - 3) more")
                    .font(.akira(.caption2))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 18)
        .padding(.horizontal, 2)
    }

    private func allDayChip(_ item: CalendarItem) -> some View {
        Button {
            appModel.selectedItem = item
        } label: {
            HStack(spacing: 4) {
                if item.isTask {
                    Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                        .imageScale(.small)
                }
                Text(item.title)
                    .font(dates.count > 1 ? .akira(size: 8.5) : .akira(.caption))
                    .lineLimit(1)
                    .allowsTightening(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, dates.count > 1 ? 3 : 6)
            .padding(.vertical, 2)
            .background(item.calendarColor.opacity(0.25), in: RoundedRectangle(cornerRadius: 4))
            .foregroundStyle(item.calendarColor)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Grid

    private var grid: some View {
        HStack(alignment: .top, spacing: 0) {
            hourGutter
            ForEach(dates, id: \.self) { date in
                dayColumn(date)
            }
        }
    }

    private var hourGutter: some View {
        VStack(spacing: 0) {
            ForEach(0..<24, id: \.self) { hour in
                Text(hourLabel(hour))
                    .font(.akira(size: 9))
                    .lineLimit(1)
                    .foregroundStyle(.secondary)
                    .frame(width: gutterWidth, height: hourHeight, alignment: .topTrailing)
                    .padding(.trailing, 4)
                    .id("hour-\(hour)")
            }
        }
    }

    private func hourLabel(_ hour: Int) -> String {
        let calendar = appModel.calendar
        let date = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: .now) ?? .now
        return TimeFormatting.hour.string(from: date)
    }

    private func dayColumn(_ date: Date) -> some View {
        let timedItems = appModel.items(on: date).filter { !$0.isAllDay && !$0.isTask }
        let placements = TimedEventLayout.placements(for: timedItems)
        return ZStack(alignment: .topLeading) {
            hourLines
            GeometryReader { geometry in
                ForEach(placements, id: \.self) { placement in
                    eventBlock(placement, on: date, columnWidth: geometry.size.width)
                }
                if appModel.calendar.isDateInToday(date) {
                    nowIndicator(width: geometry.size.width)
                }
            }
        }
        .frame(height: hourHeight * 24)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .leading) { Divider() }
    }

    private var hourLines: some View {
        VStack(spacing: 0) {
            ForEach(0..<24, id: \.self) { _ in
                Divider()
                    .frame(height: hourHeight, alignment: .top)
            }
        }
    }

    private func eventBlock(
        _ placement: TimedEventLayout.Placement, on date: Date, columnWidth: CGFloat
    ) -> some View {
        let item = placement.item
        let dayStart = appModel.calendar.startOfDay(for: date)
        let start = max(item.startDate ?? dayStart, dayStart)
        let end = min(TimedEventLayout.effectiveEnd(of: item), dayStart.adding(days: 1, appModel.calendar))
        let yStart = CGFloat(start.timeIntervalSince(dayStart) / 3600) * hourHeight
        let height = max(CGFloat(end.timeIntervalSince(start) / 3600) * hourHeight, 14)
        let width = columnWidth / CGFloat(placement.columnCount)

        return TimedEventBlock(item: item) {
            appModel.selectedItem = item
        }
        .frame(width: max(width - 2, 10), height: height)
        .offset(x: CGFloat(placement.column) * width + 1, y: yStart)
    }

    private func nowIndicator(width: CGFloat) -> some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let dayStart = appModel.calendar.startOfDay(for: context.date)
            let y = CGFloat(context.date.timeIntervalSince(dayStart) / 3600) * hourHeight
            HStack(spacing: 0) {
                Circle().fill(Color.fantastical).frame(width: 7, height: 7)
                Rectangle().fill(Color.fantastical).frame(height: 1.5)
            }
            .frame(width: width)
            .offset(y: y - 3.5)
        }
    }
}
