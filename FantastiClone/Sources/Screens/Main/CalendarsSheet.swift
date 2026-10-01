import SwiftUI

/// Calendar visibility and set switching, reachable from the main screen so the
/// sidebar isn't the only place to change what's shown (it's absent on iPhone).
struct CalendarsSheet: View {
    @Environment(AppModel.self) private var appModel
    @Environment(\.dismiss) private var dismiss
    @State private var editingSet: CalendarSet?
    @State private var creatingCalendar = false

    var body: some View {
        @Bindable var calendarSets = appModel.calendarSets
        NavigationStack {
            List {
                Section("Calendar Set") {
                    Picker("Calendar Set", selection: $calendarSets.activeSetID) {
                        Text("All Calendars").tag(UUID?.none)
                        ForEach(appModel.calendarSets.sets) { set in
                            Text(set.name).tag(UUID?.some(set.id))
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()

                    Button("New Set…", systemImage: "plus") {
                        editingSet = CalendarSet(name: "New Set")
                    }
                    Button("New Calendar…", systemImage: "calendar.badge.plus") {
                        creatingCalendar = true
                    }
                    if let active = appModel.calendarSets.activeSet {
                        Button("Edit Set…", systemImage: "pencil") {
                            editingSet = active
                        }
                        if active.id != CalendarSetsStore.busySetID {
                            Button("Delete Set", systemImage: "trash", role: .destructive) {
                                appModel.calendarSets.remove(id: active.id)
                            }
                        }
                    }
                }

                calendarSections
            }
            .navigationTitle("Calendars")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(item: $editingSet) { set in
                CalendarSetEditorView(set: set)
            }
            .sheet(isPresented: $creatingCalendar) {
                CalendarCreationView()
            }
        }
        #if os(macOS)
        .frame(minWidth: 360, minHeight: 460)
        #endif
    }

    @ViewBuilder private var calendarSections: some View {
        Section("Calendars") {
            ForEach(appModel.events.eventCalendars) { calendarRow($0) }
        }
        ForEach(appModel.google.accounts) { account in
            Section(account.email ?? "Google") {
                ForEach(appModel.google.calendars(for: account.id)) { calendarRow($0) }
            }
        }
        Section("Task Lists") {
            ForEach(appModel.events.reminderLists) { calendarRow($0) }
        }
    }

    private func calendarRow(_ calendar: CalendarInfo) -> some View {
        HStack {
            Button {
                appModel.toggleVisibility(of: calendar)
            } label: {
                HStack {
                    Circle()
                        .fill(calendar.color)
                        .frame(width: 10, height: 10)
                    Text(calendar.title)
                        .lineLimit(1)
                        .foregroundStyle(.primary)
                    Spacer()
                    if appModel.isVisible(calendar) {
                        Image(systemName: "checkmark")
                            .imageScale(.small)
                            .foregroundStyle(Color.fantastical)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Menu {
                Picker(
                    "Prominent Alarms",
                    selection: calendarProminenceBinding(for: calendar)
                ) {
                    ForEach(ProminentAlertPreference.allCases) { preference in
                        Text(preference.displayName(inheriting: appModel.settings
                            .defaultProminentAlertPreference(forCalendarID: nil)))
                            .tag(preference)
                    }
                }
            } label: {
                let preference = appModel.settings.prominentAlertPreference(forCalendarID: calendar.id)
                Image(systemName: preference.symbolName)
                    .foregroundStyle(.secondary)
            }
            .accessibilityLabel("Prominent alarms for \(calendar.title)")
        }
    }

    private func calendarProminenceBinding(for calendar: CalendarInfo) -> Binding<ProminentAlertPreference> {
        Binding(
            get: { appModel.settings.prominentAlertPreference(forCalendarID: calendar.id) },
            set: { appModel.setProminentAlertPreference($0, for: calendar) }
        )
    }
}
