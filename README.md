# FantastiClone

A Fantastical-style calendar app for iOS and macOS, built with SwiftUI on top of EventKit.
Events and tasks live in the system calendar/reminders database, so everything syncs through
iCloud (or Google/Exchange accounts configured in System Settings) automatically.

## Features

- **Natural language input** — type "Lunch with Alex tomorrow at 1pm at Cafe Rio /work
  alert 10 minutes repeat weekly" and watch the live preview interpret it. Supports dates,
  times, ranges ("3-4pm"), durations, locations, invitees, `/calendar` keys, alerts,
  recurrence (including "every weekday", "every mon and wed", "until Aug 30"), priorities
  (`!`, `!!`, `!!!`), `note:` notes, and task keywords ("task", "todo", "remind me to").
- **Six views** — DayTicker list, Day, Week, Month, Quarter, and Year (⌘1–⌘6 on Mac).
- **Tasks** — reminders shown inline with events, checkbox completion, overdue section.
- **Calendar sets** — named groups of calendars/lists with quick switching.
- **Weather** — 10-day forecast in the DayTicker and day headers (Open-Meteo, no API key;
  set your city in Settings).
- **Templates** — save any event as a template, instantiate from the + menu.
- **Search** — full-text across titles, locations, and notes (±1 year).
- **Conference call detection** — Zoom/Meet/Teams/Webex/FaceTime links get a Join Call button.
- **Mac extras** — menu bar mini window (mini month + up next + NLP input), Settings window,
  keyboard shortcuts (⌘T today, ⌘⇧T go to date, ⌘N/⌘⇧N new event/task, ⌘F search).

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
