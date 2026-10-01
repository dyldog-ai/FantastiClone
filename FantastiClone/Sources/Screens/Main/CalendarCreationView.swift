import SwiftUI

/// Creates a local or account-backed EventKit calendar or reminder list.
struct CalendarCreationView: View {
    @Environment(AppModel.self) private var appModel
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var kind: CalendarInfo.Kind = .events
    @State private var sourceID = ""

    private var sources: [CalendarSource] {
        appModel.events.calendarSources(for: kind)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(kind == .events ? "Calendar Name" : "Task List Name", text: $title)
                    Picker("Type", selection: $kind) {
                        Text("Calendar").tag(CalendarInfo.Kind.events)
                        Text("Task List").tag(CalendarInfo.Kind.reminders)
                    }
                }
                Section("Account") {
                    if sources.isEmpty {
                        ContentUnavailableView(
                            "No Writable Accounts",
                            systemImage: "calendar.badge.exclamationmark",
                            description: Text("Add an iCloud, Exchange, or other writable calendar account in System Settings.")
                        )
                    } else {
                        Picker("Save To", selection: $sourceID) {
                            ForEach(sources) { source in
                                Text(source.title).tag(source.id)
                            }
                        }
                    }
                }
            }
            .navigationTitle(kind == .events ? "New Calendar" : "New Task List")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { addCalendar() }
                        .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || sourceID.isEmpty)
                }
            }
        }
        .onAppear { selectFirstSource() }
        .onChange(of: kind) { _, _ in selectFirstSource() }
        #if os(macOS)
        .frame(minWidth: 360, minHeight: 280)
        #endif
    }

    private func selectFirstSource() {
        sourceID = sources.first?.id ?? ""
    }

    private func addCalendar() {
        appModel.createCalendar(title: title, kind: kind, sourceID: sourceID)
        if appModel.lastErrorMessage == nil {
            dismiss()
        }
    }
}
