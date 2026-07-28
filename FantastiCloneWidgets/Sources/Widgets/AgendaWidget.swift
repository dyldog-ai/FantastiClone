import SwiftUI
import WidgetKit

/// A day-grouped agenda list — Fantastical's Calendar/Events widget.
struct AgendaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AgendaWidget", provider: CalendarProvider()) { entry in
            AgendaWidgetView(entry: entry)
                .widgetBackground()
        }
        .configurationDisplayName("Agenda")
        .description("Upcoming events grouped by day.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct AgendaWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CalendarEntry

    /// A flat row list so the view builder stays free of mutation.
    private enum AgendaRow: Identifiable {
        case header(Date)
        case allDay(Date, [WidgetItem])
        case item(WidgetItem)

        var id: String {
            switch self {
            case .header(let date): "h-\(date.timeIntervalSince1970)"
            case .allDay(let date, _): "a-\(date.timeIntervalSince1970)"
            case .item(let item): "i-\(item.id)"
            }
        }
    }

    private var maxItems: Int {
        family == .systemLarge ? 9 : 3
    }

    private var rows: [AgendaRow] {
        var rows: [AgendaRow] = []
        var used = 0
        for group in entry.eventsByDay() where used < maxItems {
            let slice = Array(group.items.prefix(maxItems - used))
            guard !slice.isEmpty else { continue }
            let allDayEvents = slice.filter { $0.isAllDay && !$0.isTask }
            let timedItems = slice.filter { !($0.isAllDay && !$0.isTask) }
            rows.append(.header(group.day))
            if !allDayEvents.isEmpty {
                rows.append(.allDay(group.day, allDayEvents))
            }
            rows.append(contentsOf: timedItems.map(AgendaRow.item))
            used += slice.count
        }
        return rows
    }

    var body: some View {
        if !entry.hasAccess {
            WidgetNoAccessView()
        } else {
            VStack(alignment: .leading, spacing: 6) {
                WidgetHeader(date: entry.date, weather: entry.weather)
                Divider()
                agenda
                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder private var agenda: some View {
        if rows.isEmpty {
            Text("No upcoming events")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            VStack(alignment: .leading, spacing: 5) {
                ForEach(rows) { row in
                    switch row {
                    case .header(let day):
                        Text(WidgetFormatters.dayHeading(day))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    case .allDay(_, let items):
                        WidgetAllDayEventStrip(items: items)
                    case .item(let item):
                        WidgetItemRow(item: item)
                    }
                }
            }
        }
    }
}
