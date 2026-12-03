import SwiftUI
import WidgetKit

/// A compact event/task line used across several widgets.
struct WidgetItemRow: View {
    @Environment(\.widgetFamily) private var family
    let item: WidgetItem
    var showsTime = true
    /// When true, prefixes the time with the day for non-today items.
    var showsDay = false
    /// For rows in a small-widget-width column inside a larger widget.
    var forcesCompact = false

    /// The small widget is too narrow for Akira at caption size and full time ranges.
    private var isCompact: Bool {
        forcesCompact || family == .systemSmall
    }

    private var detailText: String {
        if isCompact { return item.compactScheduleText() }
        return showsDay ? item.scheduleText() : item.timeText
    }

    var body: some View {
        HStack(spacing: 6) {
            if item.isTask {
                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.akira(.caption2))
                    .foregroundStyle(item.color.color)
            }
            textStack
                .padding(.leading, item.isTask ? 0 : 9)
                .overlay(alignment: .leading) {
                    // An overlay keeps the bar to the text's height; as a sibling
                    // it would stretch to fill the widget.
                    if !item.isTask {
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(item.color.color)
                            .frame(width: 3)
                    }
                }
            Spacer(minLength: 0)
            if !isCompact, item.conferenceURL != nil {
                Image(systemName: "video.fill")
                    .font(.akira(.caption2))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var textStack: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(item.title)
                .font(isCompact ? .akira(size: 10) : .akira(.caption))
                .lineLimit(2)
                .allowsTightening(true)
                .layoutPriority(1)
            if showsTime, !detailText.isEmpty {
                Text(detailText)
                    .font(isCompact ? .akira(size: 8.5) : .akira(.caption2))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }
}

/// The small header shown at the top of the medium/large widgets.
struct WidgetHeader: View {
    let date: Date
    var weather: WidgetWeather?

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: -2) {
                Text(WidgetFormatters.weekdayShort.string(from: date).uppercased())
                    .font(.akira(.caption2))
                    .foregroundStyle(Color.fantastical)
                Text(WidgetFormatters.dayNumber.string(from: date))
                    .font(.akira(.title2))
            }
            Spacer()
            if let weather {
                HStack(spacing: 3) {
                    Image(systemName: weather.symbolName)
                    Text("\(weather.high) / \(weather.low)")
                }
                .font(.akira(.caption2))
                .foregroundStyle(.secondary)
            }
        }
    }
}

/// Shown when calendar access hasn't been granted to the widget.
struct WidgetNoAccessView: View {
    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.akira(.title3))
                .foregroundStyle(Color.fantastical)
            Text("Open FantastiClone to grant calendar access")
                .font(.akira(.caption2))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .padding(8)
    }
}

extension View {
    /// The system-required widget container background.
    func widgetBackground() -> some View {
        font(.akira(.body))
            .containerBackground(.background, for: .widget)
    }
}
