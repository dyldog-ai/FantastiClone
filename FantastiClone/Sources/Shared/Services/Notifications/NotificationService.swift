import Foundation
import UserNotifications

#if os(iOS)
import AlarmKit
#endif

/// Schedules alerts for upcoming events and tasks.
///
/// On iOS 26 and later, alarms use AlarmKit, which presents an interruptive,
/// system-managed alarm experience. Other platforms, and devices where AlarmKit
/// access is unavailable, use local notifications as a fallback.
@MainActor
final class NotificationService {
    /// iOS keeps at most 64 pending notifications per app; stay well under.
    private static let maxScheduled = 60
    private static let idPrefix = "fantasticlone.alarm."

    private let center = UNUserNotificationCenter.current()
    private var isAuthorized = false
    /// The latest reschedule; each one waits for the previous to finish.
    private var rescheduling: Task<Void, Never>?

    /// Asks for permission once; safe to call on every launch.
    func requestAuthorization() async {
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        isAuthorized = granted

        #if os(iOS)
        if #available(iOS 26.0, *) {
            _ = try? await AlarmManager.shared.requestAuthorization()
        }
        #endif
    }

    /// Replaces all previously scheduled alerts with ones derived from `items`.
    /// Only future fire times are scheduled, soonest first, up to the cap.
    ///
    /// Agenda reloads overlap, so runs are chained: two runs interleaving
    /// across their awaits would each create an alarm for the same alert and
    /// lose track of one of them.
    func reschedule(
        with items: [CalendarItem],
        calendar: Calendar,
        usesProminentAlarm: (CalendarItem) -> Bool
    ) async {
        let upcoming = upcomingAlerts(from: items, usesProminentAlarm: usesProminentAlarm)
        let previous = rescheduling
        let task = Task {
            await previous?.value
            let alarmKitAlertIDs = await rescheduleAlarmKitAlerts(upcoming.filter(\.usesProminentAlarm))
            await rescheduleLocalNotifications(
                upcoming.filter { !alarmKitAlertIDs.contains($0.identifier) },
                calendar: calendar
            )
        }
        rescheduling = task
        await task.value
    }

    private func upcomingAlerts(
        from items: [CalendarItem],
        usesProminentAlarm: (CalendarItem) -> Bool
    ) -> [ScheduledAlert] {
        let now = Date.now
        let alerts = items
            .filter { !$0.isCompleted }
            .flatMap { item in
                item.alarmOffsetsMinutes.compactMap { offset -> ScheduledAlert? in
                    guard let start = item.startDate else { return nil }
                    let fireDate = start.addingTimeInterval(TimeInterval(-offset * 60))
                    guard fireDate > now else { return nil }
                    return ScheduledAlert(
                        item: item,
                        offset: offset,
                        fireDate: fireDate,
                        usesProminentAlarm: usesProminentAlarm(item)
                    )
                }
            }
            .sorted { $0.fireDate < $1.fireDate }

        // An imported event can contain the same relative alarm more than once.
        // AlarmKit assigns each schedule a new UUID, so scheduling duplicates
        // leaves earlier alarms orphaned and able to fire repeatedly.
        var identifiers = Set<String>()
        return Array(alerts.filter { identifiers.insert($0.identifier).inserted }.prefix(Self.maxScheduled))
    }

    private func rescheduleLocalNotifications(_ alerts: [ScheduledAlert], calendar: Calendar) async {
        guard isAuthorized else { return }

        // Clear our own pending requests (leave any from other sources untouched).
        let pending = await center.pendingNotificationRequests()
        let ours = pending.map(\.identifier).filter { $0.hasPrefix(Self.idPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: ours)

        for alert in alerts {
            let content = UNMutableNotificationContent()
            content.title = alert.item.title
            content.body = Self.body(for: alert)
            content.sound = .default

            let components = calendar.dateComponents(
                [.year, .month, .day, .hour, .minute], from: alert.fireDate
            )
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(
                identifier: "\(Self.idPrefix)\(alert.identifier)",
                content: content,
                trigger: trigger
            )
            try? await center.add(request)
        }
    }

    #if os(iOS)
    @available(iOS 26.0, *)
    private struct EventAlarmMetadata: AlarmMetadata {}

    @available(iOS 26.0, *)
    private static let alarmIdentifiersKey = "fantasticlone.alarm-kit-identifiers"

    /// AlarmKit IDs must be UUIDs, so retain the generated IDs in order to
    /// cancel and replace only alarms owned by this app on the next refresh.
    @available(iOS 26.0, *)
    private func scheduleAlarmKitAlerts(_ alerts: [ScheduledAlert]) async -> Set<String> {
        let defaults = UserDefaults.standard
        let tracked = (defaults.dictionary(forKey: Self.alarmIdentifiersKey) as? [String: String] ?? [:])
            .compactMapValues(UUID.init(uuidString:))
        let live = (try? AlarmManager.shared.alarms).map { Set($0.map(\.id)) }

        // Keep unchanged alarms in place. Replacing every alarm whenever the
        // agenda refreshes can recreate one that the user has just dismissed.
        let plan = AlarmSchedulePlan(desired: alerts.map(\.identifier), tracked: tracked, live: live)
        for identifier in plan.cancelled {
            try? AlarmManager.shared.cancel(id: identifier)
        }

        guard AlarmManager.shared.authorizationState == .authorized else {
            defaults.removeObject(forKey: Self.alarmIdentifiersKey)
            return []
        }

        var identifiers = plan.kept.mapValues(\.uuidString)
        var scheduled = Set(identifiers.keys)
        let pending = Set(plan.toSchedule)
        for alert in alerts where pending.contains(alert.identifier) {
            let identifier = UUID()
            let presentation = alarmPresentation(title: alert.item.title)
            let attributes = AlarmAttributes<EventAlarmMetadata>(
                presentation: presentation,
                tintColor: .fantastical
            )
            let configuration = AlarmManager.AlarmConfiguration.alarm(
                schedule: .fixed(alert.fireDate),
                attributes: attributes,
                sound: .default
            )

            do {
                _ = try await AlarmManager.shared.schedule(id: identifier, configuration: configuration)
                identifiers[alert.identifier] = identifier.uuidString
                scheduled.insert(alert.identifier)
            } catch {
                continue
            }
        }
        defaults.set(identifiers, forKey: Self.alarmIdentifiersKey)
        return scheduled
    }

    @available(iOS 26.0, *)
    private func alarmPresentation(title: String) -> AlarmPresentation {
        let title = LocalizedStringResource(stringLiteral: title)
        if #available(iOS 26.1, *) {
            return AlarmPresentation(alert: .init(title: title))
        }
        let dismissButton = AlarmButton(
            text: "Dismiss",
            textColor: .white,
            systemImageName: "xmark"
        )
        return AlarmPresentation(alert: .init(title: title, stopButton: dismissButton))
    }
    #endif

    private func rescheduleAlarmKitAlerts(_ alerts: [ScheduledAlert]) async -> Set<String> {
        #if os(iOS)
        if #available(iOS 26.0, *) {
            return await scheduleAlarmKitAlerts(alerts)
        }
        #endif
        return []
    }

    private struct ScheduledAlert {
        let item: CalendarItem
        let offset: Int
        let fireDate: Date
        let usesProminentAlarm: Bool

        var identifier: String {
            "\(item.id).\(offset).\(Int(fireDate.timeIntervalSince1970))"
        }
    }

    private static func body(for alert: ScheduledAlert) -> String {
        guard let start = alert.item.startDate else { return "" }
        if alert.item.isAllDay {
            return alert.item.isTask ? "Due today" : "All-day"
        }
        let time = start.formatted(date: .omitted, time: .shortened)
        if alert.offset <= 0 { return time }
        return "\(time) — in \(offsetPhrase(alert.offset))"
    }

    /// "10 minutes", "1 hour", "1 day" — a compact lead-time phrase.
    private static func offsetPhrase(_ minutes: Int) -> String {
        switch minutes {
        case ..<60:
            "\(minutes) minute\(minutes == 1 ? "" : "s")"
        case ..<1440:
            "\(minutes / 60) hour\(minutes / 60 == 1 ? "" : "s")"
        default:
            "\(minutes / 1440) day\(minutes / 1440 == 1 ? "" : "s")"
        }
    }
}
