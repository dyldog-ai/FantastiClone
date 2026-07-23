import SwiftUI
import WidgetKit

/// Upcoming and overdue tasks — Fantastical's Tasks widget.
struct TasksWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TasksWidget", provider: CalendarProvider()) { entry in
            TasksWidgetView(entry: entry)
                .widgetBackground()
        }
        .configurationDisplayName("Tasks")
        .description("Your upcoming and overdue tasks.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct TasksWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CalendarEntry

    private var maxRows: Int {
        switch family {
        case .systemSmall: 3
        case .systemLarge: 10
        default: 4
        }
    }

    var body: some View {
        if !entry.hasAccess {
            WidgetNoAccessView()
        } else {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("TASKS")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color.fantastical)
                    Spacer()
                    if !entry.incompleteTasks.isEmpty {
                        Text("\(entry.incompleteTasks.count)")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.secondary)
                    }
                }
                list
                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder private var list: some View {
        if entry.incompleteTasks.isEmpty {
            Text("All caught up 🎉")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            VStack(alignment: .leading, spacing: 5) {
                ForEach(entry.incompleteTasks.prefix(maxRows)) { task in
                    WidgetItemRow(item: task, showsDay: true)
                }
            }
        }
    }
}
