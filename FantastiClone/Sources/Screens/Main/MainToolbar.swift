import SwiftUI

/// Shared toolbar: view switcher, today, search, and the new-item button.
struct MainToolbar: ToolbarContent {
    @Environment(AppModel.self) private var appModel

    var body: some ToolbarContent {
        @Bindable var appModel = appModel

        ToolbarItemGroup(placement: .principal) {
            Picker("View", selection: $appModel.viewKind) {
                ForEach(CalendarViewKind.allCases) { kind in
                    Text(kind.displayName).tag(kind)
                }
            }
            .pickerStyle(.segmented)
            .fixedSize()
        }

        ToolbarItemGroup(placement: .primaryAction) {
            Button("Today", systemImage: "calendar.circle") {
                appModel.goToToday()
            }
            Button("Go to Date", systemImage: "arrow.turn.right.down") {
                appModel.goToDatePresented = true
            }
            Button("Search", systemImage: "magnifyingglass") {
                appModel.searchPresented = true
            }
            Menu {
                Button("New Event", systemImage: "calendar.badge.plus") {
                    appModel.beginNewEvent()
                }
                Button("New Task", systemImage: "checkmark.circle") {
                    appModel.beginNewTask()
                }
                if !appModel.templates.templates.isEmpty {
                    Divider()
                    ForEach(appModel.templates.templates) { template in
                        Button(template.name) {
                            appModel.editorDraft = appModel.templates.instantiate(
                                template, on: appModel.selectedDate, calendar: appModel.calendar
                            )
                        }
                    }
                }
            } label: {
                Label("New", systemImage: "plus")
            }
            #if os(iOS)
            NavigationLink {
                SettingsView()
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
            #endif
        }
    }
}
