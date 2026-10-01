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

            accountsSection

            Section("Defaults") {
                Picker("Default Calendar", selection: $settings.defaultCalendarID) {
                    Text("System Default").tag(String?.none)
                    ForEach(appModel.allEventCalendars.filter(\.allowsModifications)) { calendar in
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

            Section("Alerts") {
                Toggle("Use Prominent Alarms", isOn: $settings.usesProminentAlerts)
                Text("Calendar and event settings can override this default.")
                    .font(.akira(.caption))
                    .foregroundStyle(.secondary)
            }

            Section("Maps & Travel") {
                Picker("Open Locations In", selection: $settings.mapApplication) {
                    ForEach(MapApplication.allCases) { application in
                        Text(application.displayName).tag(application)
                    }
                }
                Text("Travel times use your current location when it is available.")
                    .font(.akira(.caption))
                    .foregroundStyle(.secondary)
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
                            .font(.akira(.caption))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Settings")
        .alert(
            "Google",
            isPresented: Binding(
                get: { appModel.google.lastError != nil },
                set: { if !$0 { appModel.google.dismissError() } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(appModel.google.lastError ?? "")
        }
        .task(id: settings.weatherCity) {
            guard settings.showWeather else { return }
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            await appModel.weather.refresh(city: settings.weatherCity, force: true)
        }
        .onChange(of: settings.usesProminentAlerts) {
            Task { await appModel.rescheduleAlerts() }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 480)
        #endif
    }

    @ViewBuilder private var accountsSection: some View {
        Section("Accounts") {
            if !appModel.google.isConfigured {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Google Calendar", systemImage: "calendar")
                        .font(.akira(.body))
                    Text("To connect a Google account, add your OAuth client ID as \"GIDClientID\" in the app's Info.plist.")
                        .font(.akira(.caption))
                        .foregroundStyle(.secondary)
                }
            } else {
                ForEach(appModel.google.accounts) { account in
                    accountRow(account)
                }
                Button {
                    Task { await appModel.google.addAccount() }
                } label: {
                    Label(
                        appModel.google.isSignedIn ? "Add Another Account" : "Connect Google Calendar",
                        systemImage: "person.badge.plus"
                    )
                }
            }
        }
    }

    private func accountRow(_ account: GoogleAccount) -> some View {
        let calendarCount = appModel.google.calendars(for: account.id).count
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Label(account.email ?? "Google", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(Color.fantastical)
                Text("\(calendarCount) calendar\(calendarCount == 1 ? "" : "s")")
                    .font(.akira(.caption))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Sign Out", role: .destructive) {
                appModel.google.signOut(accountID: account.id)
            }
        }
    }
}
