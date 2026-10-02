# FantastiClone

A Fantastical-style calendar app for iOS and macOS, built with SwiftUI on top of EventKit.
Events and tasks live in the system calendar/reminders database, so everything syncs through
iCloud (or Google/Exchange accounts configured in System Settings) automatically.

## Features

- **Natural language input** — type "Lunch with Alex tomorrow at 1pm at Cafe Rio /work
  alert 10 minutes repeat weekly" and watch the live preview interpret it. Supports dates,
  times, ranges ("3-4pm"), durations, locations, invitees, `/calendar` keys, alerts,
  recurrence (including "every weekday", "every mon and wed", "until Aug 30"), plus a weekly weekday picker in the editor, priorities
  (`!`, `!!`, `!!!`), `note:` notes, and task keywords ("task", "todo", "remind me to").
- **Six views** — DayTicker list, Day, Week, Month, Quarter, and Year (⌘1–⌘6 on Mac).
- **Tasks** — reminders shown inline with events, checkbox completion, overdue section.
- **Recurring event deletion** — choose whether to remove only the selected occurrence or that occurrence and every following occurrence for EventKit and Google Calendar events.
- **Multiple alerts** — add several alert times to an event or task. On iOS 26+, alerts use AlarmKit for a prominent, system-managed alarm experience; other platforms use local notifications.
- **Calendar sets** — named groups of calendars/lists with quick switching.
- **Calendar management** — create new event calendars and task lists directly in any writable system calendar account.
- **Weather** — 10-day forecast in the DayTicker and day headers (Open-Meteo, no API key;
  set your city in Settings).
- **Templates** — save any event as a template, instantiate from the + menu.
- **Search** — full-text across titles, locations, and notes (±1 year).
- **Location search & travel** — search MapKit places in the event editor, open event locations in Apple Maps, Google Maps, or Waze, and see current-location drive/walk/transit estimates.
- **Conference call detection** — Zoom/Meet/Teams/Webex/FaceTime links get a Join Call button.
- **Google Calendar** — connect a Google account directly (OAuth), read its calendars and
  events alongside your system calendars, and create/edit/delete Google events.
- **Widgets** — a WidgetKit extension with Up Next, Agenda, Calendar (month), Tasks, Next
  Call, and iOS lock screen (rectangular/inline/circular) widgets. They share the app's
  active calendar set and weather city through an app group, so they show the same calendars
  and forecast as the app.
- **Developer notes** — shake the root calendar screen on iOS, or select **Notes** in the
  Mac toolbar, to edit a plain-text note stored in iCloud Drive.
- **Mac extras** — menu bar mini window (mini month + up next + NLP input), Settings window,
  keyboard shortcuts (⌘T today, ⌘⇧T go to date, ⌘N/⌘⇧N new event/task, ⌘F search).

## Google Calendar setup

Google account sync is a direct OAuth integration (not via the OS). To enable it:

1. In the [Google Cloud Console](https://console.cloud.google.com/), create an OAuth client
   ID of type **iOS** and enable the Google Calendar API.
2. Put the client ID in `Project.swift` under the app target's `GIDClientID` Info.plist key,
   then run `tuist generate`.
3. In the app, open **Settings → Accounts → Connect Google Calendar** and sign in.

Without a client ID configured, the Accounts section shows setup instructions and the rest of
the app works normally against your system (iCloud/Google-via-OS/Exchange) calendars.

## Developer notes setup

Developer notes use QYayKit and require the host app's provisioning profile to allow the shared
`iCloud.com.qyay.QYay` container with **iCloud Documents** enabled. The Tuist manifest supplies
the corresponding Info.plist and entitlement declarations; configure that container in Signing &
Capabilities before running on a signed device. Notes are saved only to
`Documents/QYay/FantastiClone.txt` in that container—there is no local fallback when iCloud Drive
is unavailable.

## Building

Requires Xcode 26+ and [Tuist](https://tuist.dev).

```bash
tuist generate --no-open
xcodebuild build -workspace FantastiClone.xcworkspace -scheme FantastiClone -destination "platform=macOS"
xcodebuild build -workspace FantastiClone.xcworkspace -scheme FantastiClone -destination "platform=iOS Simulator,name=iPhone 17 Pro"
```

Run tests:

```bash
xcodebuild test -workspace FantastiClone.xcworkspace -scheme FantastiClone -destination "platform=macOS"
```

## Architecture

- `FantastiClone/Sources/App` — `FantastiCloneApp` (scenes), `AppModel` (root observable
  state: services, navigation, agenda window), `AppCommands` (Mac menus).
- `Shared/Services/EventKit` — `EventKitService` wraps `EKEventStore`; snapshot models
  (`CalendarItem`, `CalendarInfo`) keep views value-typed, `EventDraft` round-trips edits.
- `Shared/Parser` — `NaturalLanguageParser` runs ordered regex rules over a `MaskedText`
  (consumed ranges are blanked so each fragment is claimed once); leftovers become the title.
- `Shared/Services` — settings (UserDefaults), calendar sets, templates, Open-Meteo weather.
- `Screens` — one folder per screen; `Components` — shared UI (DayTicker cells, mini month,
  timeline grid with overlap layout).

Tests live in `FantastiCloneTests` (parser + timeline layout).
