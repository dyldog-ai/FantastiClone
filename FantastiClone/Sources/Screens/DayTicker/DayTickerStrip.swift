import SwiftUI

/// The horizontal scrolling strip of days with event dots and weather.
struct DayTickerStrip: View {
    @Environment(AppModel.self) private var appModel

    private var days: [Date] {
        let center = appModel.calendar.startOfDay(for: .now)
        return (-60...180).map { center.adding(days: $0, appModel.calendar) }
    }

    var body: some View {
        @Bindable var appModel = appModel
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(days, id: \.self) { day in
                        DayTickerCell(date: day)
                            .id(day)
                    }
                }
            }
            .frame(height: 74)
            .onAppear {
                proxy.scrollTo(appModel.calendar.startOfDay(for: appModel.selectedDate), anchor: .center)
            }
            .onChange(of: appModel.selectedDate) {
                withAnimation {
                    proxy.scrollTo(appModel.calendar.startOfDay(for: appModel.selectedDate), anchor: .center)
                }
            }
        }
        .background(Color.cellBackground.opacity(0.5))
    }
}

/// One day in the ticker: weekday, day number, colored event dots, weather.
struct DayTickerCell: View {
    @Environment(AppModel.self) private var appModel
    let date: Date

    private var isSelected: Bool {
        date.isSameDay(as: appModel.selectedDate, appModel.calendar)
    }

    private var isToday: Bool {
        appModel.calendar.isDateInToday(date)
    }

    var body: some View {
        Button {
            appModel.selectedDate = date
        } label: {
            VStack(spacing: 3) {
                Text(TimeFormatting.weekdayShort.string(from: date).uppercased())
                    .font(.caption2)
                    .foregroundStyle(isSelected ? .white : (isToday ? Color.fantastical : .secondary))
                Text(TimeFormatting.dayNumber.string(from: date))
                    .font(.title3.weight(isToday || isSelected ? .bold : .regular))
                    .foregroundStyle(isSelected ? .white : (isToday ? Color.fantastical : .primary))
                eventDots
                weatherBadge
            }
            .frame(width: 52, height: 70)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(LinearGradient(
                            colors: [.fantastical, .fantasticalDark],
                            startPoint: .top, endPoint: .bottom
                        ))
                        .padding(2)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var eventDots: some View {
        let items = appModel.items(on: date)
        return HStack(spacing: 2) {
            ForEach(Array(items.prefix(5).enumerated()), id: \.offset) { _, item in
                Circle()
                    .fill(isSelected ? Color.white : item.calendarColor)
                    .frame(width: 4, height: 4)
            }
        }
        .frame(height: 5)
    }

    @ViewBuilder private var weatherBadge: some View {
        if appModel.settings.showWeather,
           let weather = appModel.weather.weather(on: date, calendar: appModel.calendar) {
            HStack(spacing: 2) {
                Image(systemName: weather.symbolName)
                    .font(.system(size: 8))
                Text(weather.highText)
                    .font(.system(size: 8))
            }
            .foregroundStyle(isSelected ? .white.opacity(0.9) : .secondary)
        } else {
            Color.clear.frame(height: 10)
        }
    }
}
