import SwiftUI
import WidgetKit

/// A compact event/task line used across several widgets.
struct WidgetItemRow: View {
    let item: WidgetItem
    var showsTime = true
    /// When true, prefixes the time with the day for non-today items.
    var showsDay = false

    private var detailText: String {
        showsDay ? item.scheduleText() : item.timeText
    }

    var body: some View {
        HStack(spacing: 6) {
            if item.isTask {
                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.akira(.caption2))
                    .foregroundStyle(item.color.color)
            } else {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(item.color.color)
                    .frame(width: 3)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(item.title)
                    .font(.akira(.caption))
                    .lineLimit(2)
                if showsTime, !detailText.isEmpty {
                    Text(detailText)
                        .font(.akira(.caption2))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if item.conferenceURL != nil {
                Image(systemName: "video.fill")
                    .font(.akira(.caption2))
                    .foregroundStyle(.secondary)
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
