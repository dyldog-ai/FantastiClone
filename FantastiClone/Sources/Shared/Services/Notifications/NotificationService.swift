import Foundation
import UserNotifications

/// Schedules local notifications for upcoming event and task alerts.
///
/// The system Calendar only delivers EKAlarm notifications when its own
/// account settings allow it, and Google events pulled in via the API have no
/// on-device alarms at all. To make alerts reliable regardless of source, we
/// schedule our own `UNCalendarNotificationTrigger` for every upcoming alarm.
@MainActor
final class NotificationService {
    /// iOS keeps at most 64 pending notifications per app; stay well under.
    private static let maxScheduled = 60
    private static let idPrefix = "fantasticlone.alarm."

    private let center = UNUserNotificationCenter.current()
    private var isAuthorized = false

    /// Asks for permission once; safe to call on every launch.
    func requestAuthorization() async {
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        isAuthorized = granted
    }

    /// Replaces all previously scheduled alerts with ones derived from `items`.
    /// Only future fire times are scheduled, soonest first, up to the cap.
    func reschedule(with items: [CalendarItem], calendar: Calendar) async {
        guard isAuthorized else { return }

        // Clear our own pending requests (leave any from other sources untouched).
        let pending = await center.pendingNotificationRequests()
        let ours = pending.map(\.identifier).filter { $0.hasPrefix(Self.idPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: ours)

        let now = Date.now
        let upcoming = items
            .filter { !$0.isCompleted }
            .flatMap { item in
                item.alarmOffsetsMinutes.compactMap { offset -> ScheduledAlert? in
                    guard let start = item.startDate else { return nil }
                    let fireDate = start.addingTimeInterval(TimeInterval(-offset * 60))
                    guard fireDate > now else { return nil }
                    return ScheduledAlert(item: item, offset: offset, fireDate: fireDate)
                }
            }
            .sorted { $0.fireDate < $1.fireDate }
            .prefix(Self.maxScheduled)

        for alert in upcoming {
            let content = UNMutableNotificationContent()
            content.title = alert.item.title
            content.body = Self.body(for: alert, calendar: calendar)
            content.sound = .default

            let components = calendar.dateComponents(
                [.year, .month, .day, .hour, .minute], from: alert.fireDate
            )
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(
                identifier: "\(Self.idPrefix)\(alert.item.id).\(alert.offset)",
                content: content,
                trigger: trigger
            )
            try? await center.add(request)
        }
    }

    private struct ScheduledAlert {
        let item: CalendarItem
        let offset: Int
        let fireDate: Date
    }

    private static func body(for alert: ScheduledAlert, calendar: Calendar) -> String {
        guard let start = alert.item.startDate else { return "" }
        if alert.item.isAllDay {
            return alert.item.isTask ? "Due today" : "All-day"
        }
        let time = start.formatted(date: .omitted, time: .shortened)
        if alert.offset <= 0 { return time }
        return "\(time) — in \(Self.offsetPhrase(alert.offset))"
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
