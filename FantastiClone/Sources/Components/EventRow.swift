import SwiftUI

/// A single agenda row: colored bar, title, time/location, task checkbox.
struct EventRow: View {
    let item: CalendarItem
    var onToggleTask: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            leadingAccessory
            textStack
            Spacer(minLength: 0)
            trailingAccessory
        }
        .contentShape(Rectangle())
        .opacity(item.isCompleted ? 0.4 : 1)
    }

    @ViewBuilder private var leadingAccessory: some View {
        if item.isTask {
            Button {
                onToggleTask?()
            } label: {
                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(item.calendarColor)
                    .imageScale(.large)
            }
            .buttonStyle(.plain)
        } else {
            RoundedRectangle(cornerRadius: 2)
                .fill(item.calendarColor)
                .frame(width: 4, height: 32)
        }
    }

    private var textStack: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.title)
                .font(.akira(.body))
                .strikethrough(item.isCompleted)
                .lineLimit(1)
            subtitle
        }
    }

    @ViewBuilder private var subtitle: some View {
        let time = TimeFormatting.timeRange(item)
        let location = item.location ?? ""
        if !time.isEmpty || !location.isEmpty {
            Text([time, location].filter { !$0.isEmpty }.joined(separator: "  ·  "))
                .font(.akira(.caption))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    @ViewBuilder private var trailingAccessory: some View {
        HStack(spacing: 6) {
            if item.conferenceURL != nil {
                Image(systemName: "video.fill")
                    .foregroundStyle(.secondary)
                    .imageScale(.small)
            }
            if item.hasRecurrence {
                Image(systemName: "repeat")
                    .foregroundStyle(.secondary)
                    .imageScale(.small)
            }
            if item.hasAlarms {
                Image(systemName: "bell.fill")
                    .foregroundStyle(.secondary)
                    .imageScale(.small)
            }
        }
    }
}
