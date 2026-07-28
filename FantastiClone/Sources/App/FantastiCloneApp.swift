import SwiftUI

@main
struct FantastiCloneApp: App {
    @State private var appModel = AppModel()

    var body: some Scene {
        #if os(macOS)
        WindowGroup {
            MainView()
                .environment(appModel)
                .tint(.fantastical)
        }
        .commands {
            AppCommands(appModel: appModel)
        }

        Settings {
            SettingsView()
                .environment(appModel)
                .tint(.fantastical)
                .font(.akira(.body))
        }

        MenuBarExtra {
            MiniWindowView()
                .environment(appModel)
                .tint(.fantastical)
                .font(.akira(.body))
        } label: {
            MenuBarLabel()
        }
        .menuBarExtraStyle(.window)
        #else
        WindowGroup {
            MainView()
                .environment(appModel)
                .tint(.fantastical)
        }
        #endif
    }
}
