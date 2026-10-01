import SwiftUI

/// Full event/task editor form, pre-filled from a draft (parser output,
/// template, or an existing item).
struct EventEditorView: View {
    @Environment(AppModel.self) private var appModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft: EventDraft
    @State private var hasRecurrence: Bool
    @State private var recurrence: EventDraft.Recurrence
    @State private var urlText: String
    @State private var attendeesText: String
    @State private var locationSearch = LocationSearchService()
    @State private var showsLocationResults = false

    init(draft: EventDraft) {
        _draft = State(initialValue: draft)
        _hasRecurrence = State(initialValue: draft.recurrence != nil)
        _recurrence = State(initialValue: draft.recurrence ?? .init(frequency: .weekly))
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
                    locationField
                }
            }
            dateSection
            calendarSection
            Section {
                recurrenceControls
                if draft.isTask {
                    priorityPicker
                }
            }
            alertSection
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
        .task(id: draft.location) {
            guard showsLocationResults, let location = draft.location else { return }
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            await locationSearch.search(for: location)
        }
    }

    @ViewBuilder private var locationField: some View {
        TextField("Location", text: locationBinding)
            .onChange(of: draft.location) { _, _ in
                draft.locationDetails = nil
                showsLocationResults = true
            }
        if showsLocationResults {
            if locationSearch.isSearching {
                ProgressView("Searching locations…")
            }
            LocationSearchResultsView(results: locationSearch.results) { result in
                draft.location = result.name
                draft.locationDetails = result
                showsLocationResults = false
                locationSearch.clear()
            }
        }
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
                let calendars = draft.isTask ? appModel.events.reminderLists : appModel.allEventCalendars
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

    private var alertSection: some View {
        Section("Alerts") {
            if draft.alarmOffsetsMinutes.isEmpty {
                Text("No alerts")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(draft.alarmOffsetsMinutes, id: \.self) { offset in
                    HStack {
                        Text(Self.alertLabel(for: offset))
                        Spacer()
                        Button("Remove", role: .destructive) {
                            draft.alarmOffsetsMinutes.removeAll { $0 == offset }
                        }
                    }
                }
            }

            Menu("Add Alert", systemImage: "plus") {
                ForEach(Self.availableAlertOffsets, id: \.self) { offset in
                    Button(Self.alertLabel(for: offset)) {
                        draft.alarmOffsetsMinutes.append(offset)
                        draft.alarmOffsetsMinutes.sort(by: >)
                    }
                    .disabled(draft.alarmOffsetsMinutes.contains(offset))
                }
            }

            Picker("Prominent Alarms", selection: $draft.prominentAlertPreference) {
                ForEach(ProminentAlertPreference.allCases) { preference in
                    Text(preference.displayName(inheriting: appModel.settings
                        .defaultProminentAlertPreference(forCalendarID: draft.calendarID)))
                        .tag(preference)
                }
            }
        }
    }

    private static let availableAlertOffsets = [0, 5, 10, 15, 30, 60, 120, 1440]

    private static func alertLabel(for offset: Int) -> String {
        switch offset {
        case 0: "At time of event"
        case 60: "1 hour before"
        case 120: "2 hours before"
        case 1440: "1 day before"
        default: "\(offset) minutes before"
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
            if recurrence.frequency == .weekly {
                WeekdayPicker(selectedDays: $recurrence.daysOfTheWeek)
            }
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
