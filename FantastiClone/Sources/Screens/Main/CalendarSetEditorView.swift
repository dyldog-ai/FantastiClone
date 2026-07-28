import SwiftUI

/// Create/edit a calendar set: name it and tick the calendars it includes.
struct CalendarSetEditorView: View {
    @Environment(AppModel.self) private var appModel
    @Environment(\.dismiss) private var dismiss
    @State private var set: CalendarSet

    init(set: CalendarSet) {
        _set = State(initialValue: set)
    }

    private var isNew: Bool {
        !appModel.calendarSets.sets.contains { $0.id == set.id }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Set Name", text: $set.name)
                }
                Section("Calendars") {
                    ForEach(appModel.allEventCalendars) { calendar in
                        toggleRow(calendar, ids: $set.eventCalendarIDs)
                    }
                }
                Section("Task Lists") {
                    ForEach(appModel.events.reminderLists) { calendar in
                        toggleRow(calendar, ids: $set.reminderListIDs)
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(isNew ? "New Calendar Set" : "Edit Calendar Set")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if isNew {
                            appModel.calendarSets.add(set)
                            appModel.calendarSets.activeSetID = set.id
                        } else {
                            appModel.calendarSets.update(set)
                        }
                        dismiss()
                    }
                    .disabled(set.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 380, minHeight: 460)
        #endif
    }

    private func toggleRow(_ calendar: CalendarInfo, ids: Binding<Set<String>>) -> some View {
        Toggle(isOn: Binding(
            get: { ids.wrappedValue.contains(calendar.id) },
            set: { included in
                if included {
                    ids.wrappedValue.insert(calendar.id)
                } else {
                    ids.wrappedValue.remove(calendar.id)
                }
            }
        )) {
            HStack {
                Circle().fill(calendar.color).frame(width: 10, height: 10)
                Text(calendar.title)
                Spacer()
                Text(calendar.sourceName)
                    .font(.akira(.caption))
                    .foregroundStyle(.tertiary)
            }
        }
    }
}
