import SwiftUI
import WidgetKit

/// The next video call with a tap-to-join deep link — Fantastical's call widget.
struct ConferenceCallWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ConferenceCallWidget", provider: CalendarProvider()) { entry in
            ConferenceCallWidgetView(entry: entry)
                .widgetBackground()
        }
        .configurationDisplayName("Next Call")
        .description("Your next video call, ready to join.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct ConferenceCallWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CalendarEntry

    var body: some View {
        if !entry.hasAccess {
            WidgetNoAccessView()
        } else if let call = entry.nextConferenceCall, let url = call.conferenceURL {
            callContent(call, url: url)
        } else {
            emptyState
        }
    }

    private func callContent(_ call: WidgetItem, url: URL) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("NEXT CALL", systemImage: "video.fill")
                .font(.akira(.caption2))
                .foregroundStyle(Color.fantastical)
            Spacer(minLength: 0)
            Text(call.title)
                .font(family == .systemSmall ? .akira(.footnote) : .akira(.headline))
                .lineLimit(family == .systemSmall ? 3 : 2)
                .allowsTightening(true)
            if let start = call.start {
                Text(WidgetFormatters.timeString(start))
                    .font(.akira(.caption))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Link(destination: url) {
                Text("Join")
                    .font(.akira(.caption))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .background(Color.fantastical, in: Capsule())
                    .foregroundStyle(.white)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 4) {
            Image(systemName: "video.slash")
                .font(.akira(.title3))
                .foregroundStyle(.secondary)
            Text("No upcoming calls")
                .font(.akira(.caption))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
