import SwiftUI

/// Full event/task editor form, pre-filled from a draft (parser output,
/// template, or an existing item).
struct EventEditorView: View {
    @Environment(AppModel.self) private var appModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft: EventDraft
    @State private var hasRecurrence: Bool
    @State private var recurrence: EventDraft.Recurrence
    @State private var alertMinutes: Int
    @State private var urlText: String
    @State private var attendeesText: String

    init(draft: EventDraft) {
        _draft = State(initialValue: draft)
        _hasRecurrence = State(initialValue: draft.recurrence != nil)
        _recurrence = State(initialValue: draft.recurrence ?? .init(frequency: .weekly))
        _alertMinutes = State(initialValue: draft.alarmOffsetsMinutes.first ?? -1)
        _urlText = State(initialValue: draft.url?.absoluteString ?? "")
        _attendeesText = State(initialValue: draft.attendeeNames.joined(separator: ", "))
    }

    private var isEditing: Bool {
        appModel.editingItemID != nil
    }

    var body: some View {
        NavigationStack {
            form
                .navigationTitle(isEditing ? "Edit \(draft.isTask ? "Task" : "Event")" : "New \(draft.isTask ? "Task" : "Event")")
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            appModel.editingItemID = nil
                            dismiss()
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { save() }
                            .disabled(draft.title.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 520)
        #endif
    }

    private var form: some View {
        Form {
            Section {
                kindPicker
                TextField(draft.isTask ? "Task Title" : "Event Title", text: $draft.title)
                if !draft.isTask {
                    TextField("Location", text: locationBinding)
                }
            }
            dateSection
            calendarSection
            Section {
                alertPicker
                recurrenceControls
                if draft.isTask {
                    priorityPicker
                }
            }
            Section {
                if !draft.isTask {
                    TextField("Invitees (comma separated)", text: $attendeesText)
                }
                TextField("URL", text: $urlText)
                TextField("Notes", text: notesBinding, axis: .vertical)
                    .lineLimit(3...8)
            }
        }
        .formStyle(.grouped)
    }

    private var kindPicker: some View {
        Picker("Type", selection: $draft.kind) {
            Text("Event").tag(EventDraft.Kind.event)
            Text("Task").tag(EventDraft.Kind.task)
        }
        .pickerStyle(.segmented)
        .disabled(isEditing)
    }

    @ViewBuilder private var dateSection: some View {
        Section {
            Toggle("All-day", isOn: $draft.isAllDay)
            DatePicker(
                draft.isTask ? "Due" : "Starts",
                selection: startBinding,
                displayedComponents: draft.isAllDay ? [.date] : [.date, .hourAndMinute]
            )
            if !draft.isTask, !draft.isAllDay {
                DatePicker(
                    "Ends",
                    selection: endBinding,
                    in: (draft.startDate ?? .now)...,
                    displayedComponents: [.date, .hourAndMinute]
                )
            }
        }
    }

    private var calendarSection: some View {
        Section {
            Picker(draft.isTask ? "List" : "Calendar", selection: $draft.calendarID) {
                let calendars = draft.isTask ? appModel.events.reminderLists : appModel.events.eventCalendars
                ForEach(calendars.filter(\.allowsModifications)) { calendar in
                    HStack {
                        Circle().fill(calendar.color).frame(width: 8, height: 8)
                        Text(calendar.title)
                    }
                    .tag(String?.some(calendar.id))
                }
            }
        }
    }

    private var alertPicker: some View {
        Picker("Alert", selection: $alertMinutes) {
            Text("None").tag(-1)
            Text("At time of event").tag(0)
            Text("5 minutes before").tag(5)
            Text("10 minutes before").tag(10)
            Text("15 minutes before").tag(15)
            Text("30 minutes before").tag(30)
            Text("1 hour before").tag(60)
            Text("2 hours before").tag(120)
            Text("1 day before").tag(1440)
        }
    }

    @ViewBuilder private var recurrenceControls: some View {
        Toggle("Repeat", isOn: $hasRecurrence)
        if hasRecurrence {
            Picker("Frequency", selection: $recurrence.frequency) {
                ForEach(EventDraft.Recurrence.Frequency.allCases) { frequency in
                    Text(frequency.displayName).tag(frequency)
                }
            }
            Stepper(
                "Every \(recurrence.interval) \(recurrence.frequency.unitName)\(recurrence.interval > 1 ? "s" : "")",
                value: $recurrence.interval, in: 1...99
            )
        }
    }

    private var priorityPicker: some View {
        Picker("Priority", selection: $draft.priority) {
            Text("None").tag(0)
            Text("Low").tag(9)
            Text("Medium").tag(5)
            Text("High").tag(1)
        }
    }

    // MARK: - Bindings

    private var locationBinding: Binding<String> {
        Binding(
            get: { draft.location ?? "" },
            set: { draft.location = $0.nilIfEmpty }
        )
    }

    private var notesBinding: Binding<String> {
        Binding(
            get: { draft.notes ?? "" },
            set: { draft.notes = $0.nilIfEmpty }
        )
    }

    private var startBinding: Binding<Date> {
        Binding(
            get: { draft.startDate ?? appModel.selectedDate },
            set: { newValue in
                let duration = draft.endDate?.timeIntervalSince(draft.startDate ?? newValue) ?? 3600
                draft.startDate = newValue
                if !draft.isTask {
                    draft.endDate = newValue.addingTimeInterval(max(duration, 0))
                }
            }
        )
    }

    private var endBinding: Binding<Date> {
        Binding(
            get: { draft.endDate ?? (draft.startDate ?? .now).addingTimeInterval(3600) },
            set: { draft.endDate = $0 }
        )
    }

    // MARK: - Saving

    private func save() {
        var final = draft
        final.alarmOffsetsMinutes = alertMinutes >= 0 ? [alertMinutes] : []
        final.recurrence = hasRecurrence ? recurrence : nil
        final.url = urlText.trimmingCharacters(in: .whitespaces).nilIfEmpty.flatMap { URL(string: $0) }
        final.attendeeNames = attendeesText
            .components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        if final.isTask {
            final.endDate = final.startDate
        }
        appModel.save(draft: final)
        dismiss()
    }
}
