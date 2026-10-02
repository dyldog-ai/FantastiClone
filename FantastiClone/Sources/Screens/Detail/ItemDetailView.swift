import SwiftUI

/// Read-only detail for an event or task, shown as a sheet (iOS) or popover-style sheet (Mac).
struct ItemDetailView: View {
    @Environment(AppModel.self) private var appModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let item: CalendarItem
    @State private var templateNamePrompt = false
    @State private var templateName = ""
    @State private var travelTimes: [TravelTime] = []
    @State private var deleteOptionsPresented = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            titleBlock
            Divider()
            detailRows
            Spacer(minLength: 0)
            actionRow
        }
        .padding(20)
        .frame(minWidth: 320, idealWidth: 360, minHeight: 300)
        .task(id: item.locationDetails) {
            guard let location = item.locationDetails else {
                travelTimes = []
                return
            }
            travelTimes = await TravelTimeService.estimates(to: location)
        }
        .alert("Save as Template", isPresented: $templateNamePrompt) {
            TextField("Template Name", text: $templateName)
            Button("Save") {
                appModel.saveAsTemplate(item: item, named: templateName)
                templateName = ""
            }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog(
            "Delete Repeating Event?",
            isPresented: $deleteOptionsPresented,
            titleVisibility: .visible
        ) {
            Button("Delete This Event", role: .destructive) {
                delete(scope: .thisOccurrence)
            }
            Button("Delete This and Future Events", role: .destructive) {
                delete(scope: .thisAndFutureOccurrences)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Choose whether to remove only this occurrence or this occurrence and every following occurrence.")
        }
    }

    private var titleBlock: some View {
        HStack(alignment: .top, spacing: 10) {
            if item.isTask {
                Button {
                    appModel.toggleCompletion(of: item)
                    dismiss()
                } label: {
                    Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                        .font(.akira(.title2))
                        .foregroundStyle(item.calendarColor)
                }
                .buttonStyle(.plain)
            } else {
                RoundedRectangle(cornerRadius: 2)
                    .fill(item.calendarColor)
                    .frame(width: 5, height: 40)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.akira(.title3))
                Text(scheduleText)
                    .font(.akira(.subheadline))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var scheduleText: String {
        guard let start = item.displayDate else { return "No date" }
        let day = TimeFormatting.dayHeading(start, calendar: appModel.calendar)
        return item.isAllDay ? "\(day) · all-day" : "\(day) · \(TimeFormatting.timeRange(item))"
    }

    @ViewBuilder private var detailRows: some View {
        if let conferenceURL = item.conferenceURL {
            Button {
                openURL(conferenceURL)
            } label: {
                Label("Join Call", systemImage: "video.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .fontWeight(.bold)
        }
        if let location = item.location {
            locationRows(name: location)
        }
        if !item.attendeeNames.isEmpty {
            detailRow(icon: "person.2", text: item.attendeeNames.joined(separator: ", "))
        }
        if item.hasRecurrence {
            detailRow(icon: "repeat", text: "Repeats")
        }
        if item.hasAlarms {
            detailRow(icon: "bell", text: "Has alert")
        }
        if let url = item.url {
            Button {
                openURL(url)
            } label: {
                detailRow(icon: "link", text: url.absoluteString)
            }
            .buttonStyle(.plain)
        }
        if let notes = item.notes {
            detailRow(icon: "note.text", text: notes)
        }
    }

    @ViewBuilder private func locationRows(name: String) -> some View {
        Button {
            guard let url = appModel.settings.mapApplication.url(
                for: item.locationDetails, fallbackName: name
            ) else { return }
            openURL(url)
        } label: {
            detailRow(icon: "mappin.and.ellipse", text: name)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Open in \(appModel.settings.mapApplication.displayName)")

        if !travelTimes.isEmpty {
            HStack(spacing: 12) {
                ForEach(travelTimes) { travelTime in
                    Label(travelTime.formattedDuration, systemImage: travelTime.symbolName)
                        .font(.akira(.caption))
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("\(travelTime.displayName): \(travelTime.formattedDuration)")
                }
            }
            .padding(.leading, 26)
        }
    }

    private func detailRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(.secondary)
                .frame(width: 18)
            Text(text)
                .font(.akira(.callout))
                .textSelection(.enabled)
        }
    }

    private var actionRow: some View {
        HStack {
            Button("Edit") {
                appModel.beginEditing(item: item)
            }
            Button("Template…") {
                templateNamePrompt = true
            }
            Spacer()
            Button("Delete", role: .destructive) {
                if isRepeatingEvent {
                    deleteOptionsPresented = true
                } else {
                    delete(scope: .thisAndFutureOccurrences)
                }
            }
        }
    }

    private var isRepeatingEvent: Bool {
        item.kind == .event && item.hasRecurrence
    }

    private func delete(scope: EventDeletionScope) {
        appModel.delete(item: item, scope: scope)
        dismiss()
    }
}

/// Context menu shared by agenda rows and calendar cells.
struct ItemContextMenu: View {
    @Environment(AppModel.self) private var appModel
    let item: CalendarItem
    @State private var deleteOptionsPresented = false

    var body: some View {
        Group {
            if item.isTask {
                Button(item.isCompleted ? "Mark Incomplete" : "Complete", systemImage: "checkmark.circle") {
                    appModel.toggleCompletion(of: item)
                }
            }
            Button("Edit", systemImage: "pencil") {
                appModel.beginEditing(item: item)
            }
            Button("Delete", systemImage: "trash", role: .destructive) {
                if item.kind == .event && item.hasRecurrence {
                    deleteOptionsPresented = true
                } else {
                    appModel.delete(item: item)
                }
            }
        }
        .confirmationDialog(
            "Delete Repeating Event?",
            isPresented: $deleteOptionsPresented,
            titleVisibility: .visible
        ) {
            Button("Delete This Event", role: .destructive) {
                appModel.delete(item: item, scope: .thisOccurrence)
            }
            Button("Delete This and Future Events", role: .destructive) {
                appModel.delete(item: item, scope: .thisAndFutureOccurrences)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Choose whether to remove only this occurrence or this occurrence and every following occurrence.")
        }
    }
}

extension View {
    /// Presents `appModel.selectedItem` in a detail sheet.
    func itemDetailPresentation() -> some View {
        modifier(ItemDetailPresentation())
    }
}

private struct ItemDetailPresentation: ViewModifier {
    @Environment(AppModel.self) private var appModel

    func body(content: Content) -> some View {
        @Bindable var appModel = appModel
        content.sheet(item: $appModel.selectedItem) { item in
            ItemDetailView(item: item)
                #if os(iOS)
                .presentationDetents([.medium, .large])
                #endif
        }
    }
}
