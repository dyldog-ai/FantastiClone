import SwiftUI

/// Navigation controls for the main calendar. On compact iPhone layouts, the
/// frequent actions live in the bottom bar so the calendar stays unobstructed.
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
                Text(compactNavigationTitle)
                    .font(.akira(.title2))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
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
                toolbarIconButton("Today", systemImage: "calendar.circle") {
                    appModel.goToToday()
                }
                busyToggleButton
                toolbarIconButton("Go to Date", systemImage: "arrow.turn.right.down") {
                    appModel.goToDatePresented = true
                }
                toolbarIconButton("Search", systemImage: "magnifyingglass") {
                    appModel.searchPresented = true
                }
                newItemMenu
                #if os(iOS)
                NavigationLink {
                    SettingsView()
                } label: {
                    Label("Settings", systemImage: "gearshape")
                }
                .fontWeight(.bold)
                #endif
            }
        }

        #if os(iOS)
        if isCompact {
            ToolbarItemGroup(placement: .topBarLeading) {
                toolbarIconButton("Today", systemImage: "calendar") {
                    appModel.goToToday()
                }
                busyToggleButton
            }

            if #available(iOS 26.0, *) {
                ToolbarItem(placement: .bottomBar) {
                    viewMenu
                }
                ToolbarSpacer(.fixed, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) {
                    calendarSetButton
                }
                ToolbarSpacer(placement: .bottomBar)
                ToolbarItemGroup(placement: .bottomBar) {
                    toolbarIconButton("Search", systemImage: "magnifyingglass") {
                        appModel.searchPresented = true
                    }
                    newItemMenu
                }
            } else {
                ToolbarItemGroup(placement: .bottomBar) {
                    viewMenu
                    calendarSetButton
                    Spacer()
                    toolbarIconButton("Search", systemImage: "magnifyingglass") {
                        appModel.searchPresented = true
                    }
                    newItemMenu
                }
            }
        }
        #endif
    }

    private var toolbarIconFont: Font {
        .system(size: 18, weight: .bold)
    }

    private func toolbarIconButton(
        _ title: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(toolbarIconFont)
        }
        .accessibilityLabel(title)
    }

    private var compactNavigationTitle: String {
        switch appModel.viewKind {
        case .year:
            String(appModel.calendar.component(.year, from: appModel.selectedDate))
        case .busy:
            "Busy"
        default:
            TimeFormatting.monthYear.string(from: appModel.selectedDate)
        }
    }

    private var busyToggleButton: some View {
        toolbarIconButton(
            appModel.viewKind == .busy ? "Show List" : "Show Busy",
            systemImage: appModel.viewKind == .busy ? CalendarViewKind.list.symbolName : CalendarViewKind.busy.symbolName
        ) {
            appModel.viewKind = appModel.viewKind == .busy ? .list : .busy
        }
    }

    private var calendarSetName: String {
        appModel.calendarSets.activeSet?.name ?? "All Calendars"
    }

    /// Sized down from body so long set names in Akira Expanded don't push the
    /// bar's other buttons off screen.
    private var calendarSetButton: some View {
        Button {
            appModel.calendarsPresented = true
        } label: {
            Text(calendarSetName)
                .font(.akira(.footnote))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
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
            #if os(iOS)
            NavigationLink {
                SettingsView()
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
            #endif
        } label: {
            Image(systemName: "line.3.horizontal")
                .font(toolbarIconFont)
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
            Image(systemName: "plus")
                .font(toolbarIconFont)
        }
    }
}
