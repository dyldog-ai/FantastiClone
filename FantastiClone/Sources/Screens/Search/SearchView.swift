import SwiftUI

/// Full-text search across events and tasks (±1 year window).
struct SearchView: View {
    @Environment(AppModel.self) private var appModel
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [CalendarItem] = []

    var body: some View {
        NavigationStack {
            List(results) { item in
                VStack(alignment: .leading, spacing: 2) {
                    EventRow(item: item) {
                        appModel.toggleCompletion(of: item)
                    }
                    if let date = item.displayDate {
                        Text(TimeFormatting.dayHeading(date, calendar: appModel.calendar))
                            .font(.akira(.caption2))
                            .foregroundStyle(.tertiary)
                            .padding(.leading, 14)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    appModel.selectedDate = appModel.calendar.startOfDay(for: item.displayDate ?? .now)
                    dismiss()
                }
            }
            .overlay {
                if results.isEmpty, !query.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else if query.isEmpty {
                    ContentUnavailableView(
                        "Search Events & Tasks",
                        systemImage: "magnifyingglass",
                        description: Text("Titles, locations, and notes")
                    )
                }
            }
            .searchable(text: $query, placement: .automatic, prompt: "Search events and tasks")
            .task(id: query) {
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }
                results = await appModel.events.search(query, calendarIDs: appModel.visibleCalendarIDs)
            }
            .navigationTitle("Search")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 420)
        #endif
    }
}
