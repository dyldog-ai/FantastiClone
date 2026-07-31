import QYayKit
import SwiftUI

/// The root window: sidebar (regular width) plus the active calendar view.
struct MainView: View {
    @Environment(AppModel.self) private var appModel
    @State private var notesPresented = false
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif

    var body: some View {
        @Bindable var appModel = appModel
        content
            .task {
                await appModel.start()
            }
            .task(id: appModel.agendaReloadKey) {
                await appModel.reloadAgendaIfNeeded()
            }
            .sheet(isPresented: $appModel.searchPresented) {
                SearchView()
            }
            .sheet(isPresented: $appModel.goToDatePresented) {
                GoToDateView()
            }
            .sheet(isPresented: $appModel.calendarsPresented) {
                CalendarsSheet()
            }
            .sheet(item: $appModel.editorDraft) { draft in
                EventEditorView(draft: draft)
            }
            .itemDetailPresentation()
            .alert(
                "Something Went Wrong",
                isPresented: Binding(
                    get: { appModel.lastErrorMessage != nil },
                    set: { if !$0 { appModel.lastErrorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(appModel.lastErrorMessage ?? "")
            }
            .preferredColorScheme(appModel.settings.appearance.colorScheme)
            .font(.akira(.body))
            #if os(iOS)
            .qyayNotesOnShake(configuration: .init(appName: "FantastiClone"))
            #else
            .toolbar {
                ToolbarItem {
                    Button("Notes", systemImage: "note.text") {
                        notesPresented = true
                    }
                }
            }
            .qyayNotesSheet(
                isPresented: $notesPresented,
                configuration: .init(appName: "FantastiClone")
            )
            #endif
    }

    @ViewBuilder private var content: some View {
        #if os(macOS)
        splitLayout
        #else
        if sizeClass == .regular {
            splitLayout
        } else {
            compactLayout
        }
        #endif
    }

    private var splitLayout: some View {
        NavigationSplitView {
            SidebarView()
        } detail: {
            detailContent
                .toolbar { MainToolbar() }
        }
    }

    private var compactLayout: some View {
        NavigationStack {
            detailContent
                .toolbar { MainToolbar() }
        }
    }

    @ViewBuilder private var detailContent: some View {
        VStack(spacing: 0) {
            activeView
        }
        .navigationTitle(navigationTitle)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    @ViewBuilder private var activeView: some View {
        switch appModel.viewKind {
        case .list: DayTickerListView()
        case .day: DayView()
        case .week: WeekView()
        case .month: MonthView()
        case .quarter: QuarterView()
        case .year: YearView()
        case .busy: BusyView()
        }
    }

    private var navigationTitle: String {
        switch appModel.viewKind {
        case .year:
            String(appModel.calendar.component(.year, from: appModel.selectedDate))
        case .busy:
            "Busy"
        default:
            TimeFormatting.monthYear.string(from: appModel.selectedDate)
        }
    }
}

extension EventDraft: Identifiable {
    /// Sheet presentation needs identity; drafts are value types so hashing is enough.
    var id: Int { hashValue }
}
