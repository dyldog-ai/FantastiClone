import Foundation

/// One day's worth of events and tasks, ready for display.
struct DayAgenda: Identifiable {
    let date: Date
    let items: [CalendarItem]

    var id: Date { date }
    var isEmpty: Bool { items.isEmpty }
}
