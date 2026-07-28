import SwiftUI

/// Mac/iPad sidebar: mini month, calendar set switcher, and calendar visibility.
struct SidebarView: View {
    @Environment(AppModel.self) private var appModel
    @State private var displayedMonth = Date.now.startOfMonth()
    @State private var editingSet: CalendarSet?

    var body: some View {
        @Bindable var appModel = appModel
        List {
            Section {
                miniMonth
            }
            Section("Calendar Set") {
                setPicker
            }
            calendarSections
        }
        .listStyle(.sidebar)
        .navigationTitle("FantastiClone")
        .sheet(item: $editingSet) { set in
            CalendarSetEditorView(set: set)
        }
        .onChange(of: appModel.selectedDate) {
            displayedMonth = appModel.selectedDate.startOfMonth(appModel.calendar)
        }
    }

    // MARK: - Mini month

    private var miniMonth: some View {
        @Bindable var appModel = appModel
        return VStack(spacing: 4) {
            HStack {
                Text(TimeFormatting.monthYear.string(from: displayedMonth))
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Button("Previous month", systemImage: "chevron.left") {
                    displayedMonth = displayedMonth.adding(months: -1, appModel.calendar)
                }
                Button("Next month", systemImage: "chevron.right") {
                    displayedMonth = displayedMonth.adding(months: 1, appModel.calendar)
                }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            MiniMonthView(
                month: displayedMonth,
                selectedDate: $appModel.selectedDate,
                calendar: appModel.calendar,
                activity: { appModel.items(on: $0).count },
                showsHeader: false
            )
        }
    }

    // MARK: - Calendar sets

    private var setPicker: some View {
        @Bindable var calendarSets = appModel.calendarSets
        return Group {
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
            .buttonStyle(.borderless)
            .font(.caption)

            if let active = appModel.calendarSets.activeSet {
                HStack {
                    Button("Edit Set…", systemImage: "pencil") {
                        editingSet = active
                    }
                    Spacer()
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        appModel.calendarSets.remove(id: active.id)
                    }
                }
                .buttonStyle(.borderless)
                .font(.caption)
            }
        }
    }

    // MARK: - Calendar lists

    @ViewBuilder private var calendarSections: some View {
        let visible = appModel.visibleCalendarIDs
        Section("Calendars") {
            ForEach(appModel.events.eventCalendars) { calendar in
                calendarRow(calendar, visible: visible)
            }
        }
        ForEach(appModel.google.accounts) { account in
            Section(account.email ?? "Google") {
                ForEach(appModel.google.calendars(for: account.id)) { calendar in
                    calendarRow(calendar, visible: visible)
                }
            }
        }
        Section("Task Lists") {
            ForEach(appModel.events.reminderLists) { calendar in
                calendarRow(calendar, visible: visible)
            }
        }
    }

    private func calendarRow(_ calendar: CalendarInfo, visible: Set<String>?) -> some View {
        HStack {
            Circle()
                .fill(calendar.color)
                .frame(width: 10, height: 10)
            Text(calendar.title)
                .lineLimit(1)
            Spacer()
            if visible?.contains(calendar.id) ?? true {
                Image(systemName: "checkmark")
                    .imageScale(.small)
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            toggle(calendar)
        }
    }

    /// Toggling a calendar edits the active set; with "All Calendars" active it
    /// creates an ad-hoc set minus the toggled calendar, like Fantastical's checkboxes.
    private func toggle(_ calendar: CalendarInfo) {
        let sets = appModel.calendarSets
        if var active = sets.activeSet {
            if calendar.kind == .events {
                active.eventCalendarIDs.toggleMembership(of: calendar.id)
            } else {
                active.reminderListIDs.toggleMembership(of: calendar.id)
            }
            sets.update(active)
        } else {
            var set = CalendarSet(
                name: "Custom",
                eventCalendarIDs: Set(appModel.allEventCalendars.map(\.id)),
                reminderListIDs: Set(appModel.events.reminderLists.map(\.id))
            )
            if calendar.kind == .events {
                set.eventCalendarIDs.remove(calendar.id)
            } else {
                set.reminderListIDs.remove(calendar.id)
            }
            sets.add(set)
            sets.activeSetID = set.id
        }
    }
}

extension Set {
    mutating func toggleMembership(of element: Element) {
        if contains(element) {
            remove(element)
        } else {
            insert(element)
        }
    }
}
