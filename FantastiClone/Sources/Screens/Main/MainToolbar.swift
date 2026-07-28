import SwiftUI

/// Shared toolbar: view switcher, today, search, and the new-item button.
/// Regular widths get a segmented switcher; compact iPhone gets a menu.
struct MainToolbar: ToolbarContent {
    @Environment(AppModel.self) private var appModel
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif

    private var isCompact: Bool {
        #if os(iOS)
        sizeClass == .compact
        #else
        false
        #endif
    }

    var body: some ToolbarContent {
        @Bindable var appModel = appModel

        if isCompact {
            ToolbarItem(placement: .principal) {
                viewMenu
            }
        } else {
            ToolbarItem(placement: .principal) {
                Picker("View", selection: $appModel.viewKind) {
                    ForEach(CalendarViewKind.allCases) { kind in
                        Text(kind.displayName).tag(kind)
                    }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
        }

        ToolbarItemGroup(placement: .primaryAction) {
            if !isCompact {
                Button("Today", systemImage: "calendar.circle") {
                    appModel.goToToday()
                }
                Button("Go to Date", systemImage: "arrow.turn.right.down") {
                    appModel.goToDatePresented = true
                }
            }
            Button("Search", systemImage: "magnifyingglass") {
                appModel.searchPresented = true
            }
            newItemMenu
            #if os(iOS)
            NavigationLink {
                SettingsView()
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
            #endif
        }

        #if os(iOS)
        if isCompact {
            ToolbarItem(placement: .topBarLeading) {
                Button("Today", systemImage: "calendar.circle") {
                    appModel.goToToday()
                }
            }
            ToolbarItem(placement: .topBarLeading) {
                Button("Calendars", systemImage: "calendar") {
                    appModel.calendarsPresented = true
                }
            }
        }
        #endif
    }

    private var viewMenu: some View {
        @Bindable var appModel = appModel
        return Menu {
            Picker("View", selection: $appModel.viewKind) {
                ForEach(CalendarViewKind.allCases) { kind in
                    Label(kind.displayName, systemImage: kind.symbolName).tag(kind)
                }
            }
            Divider()
            Button("Go to Date…", systemImage: "arrow.turn.right.down") {
                appModel.goToDatePresented = true
            }
        } label: {
            HStack(spacing: 4) {
                Text(appModel.viewKind.displayName)
                    .font(.headline)
                Image(systemName: "chevron.down")
                    .imageScale(.small)
            }
            .foregroundStyle(Color.fantastical)
        }
    }

    private var newItemMenu: some View {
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
    }
}
