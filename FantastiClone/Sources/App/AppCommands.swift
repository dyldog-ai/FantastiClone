#if os(macOS)
import SwiftUI

/// Mac menu bar commands with Fantastical's keyboard shortcuts:
/// ⌘1–⌘6 views, ⌘T today, ⌘⇧T go to date, ⌘N new event, ⌘⇧N new task, ⌘F search.
struct AppCommands: Commands {
    let appModel: AppModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Event") {
                appModel.beginNewEvent()
            }
            .keyboardShortcut("n", modifiers: .command)

            Button("New Task") {
                appModel.beginNewTask()
            }
            .keyboardShortcut("n", modifiers: [.command, .shift])
        }

        CommandMenu("View Options") {
            ForEach(CalendarViewKind.allCases) { kind in
                Button(kind.displayName) {
                    appModel.viewKind = kind
                }
                .keyboardShortcut(KeyEquivalent(kind.shortcutDigit), modifiers: .command)
            }

            Divider()

            Button("Go to Today") {
                appModel.goToToday()
            }
            .keyboardShortcut("t", modifiers: .command)

            Button("Go to Date…") {
                appModel.goToDatePresented = true
            }
            .keyboardShortcut("t", modifiers: [.command, .shift])

            Button("Search") {
                appModel.searchPresented = true
            }
            .keyboardShortcut("f", modifiers: .command)
        }
    }
}
#endif
