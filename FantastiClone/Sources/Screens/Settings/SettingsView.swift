import SwiftUI

/// App preferences: appearance, defaults, weather, and display options.
struct SettingsView: View {
    @Environment(AppModel.self) private var appModel

    var body: some View {
        @Bindable var settings = appModel.settings
        Form {
            Section("Appearance") {
                Picker("Theme", selection: $settings.appearance) {
                    ForEach(SettingsStore.Appearance.allCases) { appearance in
                        Text(appearance.displayName).tag(appearance)
                    }
                }
                Picker("Week Starts On", selection: $settings.weekStart) {
                    ForEach(SettingsStore.WeekStart.allCases) { start in
                        Text(start.displayName).tag(start)
                    }
                }
                Toggle("Show Week Numbers", isOn: $settings.showWeekNumbers)
            }

            Section("Defaults") {
                Picker("Default Calendar", selection: $settings.defaultCalendarID) {
                    Text("System Default").tag(String?.none)
                    ForEach(appModel.events.eventCalendars.filter(\.allowsModifications)) { calendar in
                        Text(calendar.title).tag(String?.some(calendar.id))
                    }
                }
                Picker("Default Task List", selection: $settings.defaultReminderListID) {
                    Text("System Default").tag(String?.none)
                    ForEach(appModel.events.reminderLists.filter(\.allowsModifications)) { list in
                        Text(list.title).tag(String?.some(list.id))
                    }
                }
                Picker("Default Event Duration", selection: $settings.defaultEventDurationMinutes) {
                    Text("30 minutes").tag(30)
                    Text("45 minutes").tag(45)
                    Text("1 hour").tag(60)
                    Text("90 minutes").tag(90)
                    Text("2 hours").tag(120)
                }
                Picker("Default Alert", selection: $settings.defaultAlertMinutesTimed) {
                    Text("None").tag(0)
                    Text("5 minutes before").tag(5)
                    Text("10 minutes before").tag(10)
                    Text("15 minutes before").tag(15)
                    Text("30 minutes before").tag(30)
                    Text("1 hour before").tag(60)
                }
            }

            Section("Tasks") {
                Toggle("Show Completed Tasks", isOn: $settings.showCompletedTasks)
            }

            Section("Weather") {
                Toggle("Show Weather", isOn: $settings.showWeather)
                if settings.showWeather {
                    TextField("City", text: $settings.weatherCity, prompt: Text("Cupertino"))
                    if let resolved = appModel.weather.resolvedCityName {
                        Text("Showing weather for \(resolved)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Settings")
        .task(id: settings.weatherCity) {
            guard settings.showWeather else { return }
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            await appModel.weather.refresh(city: settings.weatherCity, force: true)
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 480)
        #endif
    }
}
