import Foundation
import Testing
@testable import FantastiClone

@MainActor
struct NaturalLanguageParserTests {
    let calendar = Calendar.current
    let parser = NaturalLanguageParser()

    /// Wednesday, July 22 2026, 10:00 local time.
    var reference: Date {
        calendar.date(from: DateComponents(year: 2026, month: 7, day: 22, hour: 10))!
    }

    private func day(_ year: Int, _ month: Int, _ dayOfMonth: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: dayOfMonth))!
    }

    private func time(_ date: Date) -> (hour: Int, minute: Int) {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        return (components.hour!, components.minute!)
    }

    @Test func lunchTomorrowWithInvitee() {
        let result = parser.parse("Lunch with Alex tomorrow at 1pm", referenceDate: reference)
        let draft = result.draft
        #expect(draft.title == "Lunch")
        #expect(draft.attendeeNames == ["Alex"])
        #expect(calendar.isDate(draft.startDate!, inSameDayAs: day(2026, 7, 23)))
        #expect(time(draft.startDate!) == (13, 0))
        #expect(draft.endDate!.timeIntervalSince(draft.startDate!) == 3600)
        #expect(!draft.isAllDay)
    }

    @Test func timeRangeWithLocation() {
        let result = parser.parse("Meeting Friday 3pm to 4:30pm at HQ", referenceDate: reference)
        let draft = result.draft
        #expect(draft.title == "Meeting")
        #expect(draft.location == "HQ")
        #expect(calendar.isDate(draft.startDate!, inSameDayAs: day(2026, 7, 24)))
        #expect(time(draft.startDate!) == (15, 0))
        #expect(time(draft.endDate!) == (16, 30))
    }

    @Test func compactRangeBorrowsMeridiem() {
        let result = parser.parse("Sync 3-4pm today", referenceDate: reference)
        #expect(time(result.draft.startDate!) == (15, 0))
        #expect(time(result.draft.endDate!) == (16, 0))
    }

    @Test func taskKeywordMakesTask() {
        let result = parser.parse("task buy milk tomorrow", referenceDate: reference)
        let draft = result.draft
        #expect(draft.isTask)
        #expect(draft.title == "buy milk")
        #expect(draft.isAllDay)
        #expect(calendar.isDate(draft.startDate!, inSameDayAs: day(2026, 7, 23)))
    }

    @Test func weeklyRecurrenceOnDays() {
        let result = parser.parse("Gym every monday and wednesday at 6am", referenceDate: reference)
        let draft = result.draft
        #expect(draft.title == "Gym")
        #expect(draft.recurrence?.frequency == .weekly)
        #expect(draft.recurrence?.daysOfTheWeek == [2, 4])
        #expect(time(draft.startDate!) == (6, 0))
    }

    @Test func everyWeekdayWithAlert() {
        let result = parser.parse("Standup every weekday at 9:15am alert 5 minutes", referenceDate: reference)
        let draft = result.draft
        #expect(draft.title == "Standup")
        #expect(draft.recurrence?.daysOfTheWeek == [2, 3, 4, 5, 6])
        #expect(draft.alarmOffsetsMinutes == [5])
        #expect(time(draft.startDate!) == (9, 15))
    }

    @Test func pastMonthDayRollsToNextYear() {
        let result = parser.parse("Dentist June 5 at 9am", referenceDate: reference)
        let draft = result.draft
        #expect(draft.title == "Dentist")
        #expect(calendar.isDate(draft.startDate!, inSameDayAs: day(2027, 6, 5)))
    }

    @Test func slashDateAllDay() {
        let result = parser.parse("Party on 8/1 all day", referenceDate: reference)
        let draft = result.draft
        #expect(draft.title == "Party")
        #expect(draft.isAllDay)
        #expect(calendar.isDate(draft.startDate!, inSameDayAs: day(2026, 8, 1)))
    }

    @Test func calendarKeywordAndBareHour() {
        let result = parser.parse("Review /work at 3", referenceDate: reference)
        #expect(result.calendarKeyword == "work")
        #expect(result.draft.title == "Review")
        #expect(time(result.draft.startDate!) == (15, 0))
    }

    @Test func durationPhrase() {
        let result = parser.parse("Focus tomorrow at 9am for 2 hours", referenceDate: reference)
        let draft = result.draft
        #expect(draft.title == "Focus")
        #expect(time(draft.startDate!) == (9, 0))
        #expect(draft.endDate!.timeIntervalSince(draft.startDate!) == 2 * 3600)
    }

    @Test func noonKeyword() {
        let result = parser.parse("Call Mom at noon tomorrow", referenceDate: reference)
        #expect(time(result.draft.startDate!) == (12, 0))
        #expect(calendar.isDate(result.draft.startDate!, inSameDayAs: day(2026, 7, 23)))
    }

    @Test func passedTimeRollsToTomorrow() {
        // Reference is 10:00; "at 8am" already passed, so it rolls to tomorrow.
        let result = parser.parse("Jog at 8am", referenceDate: reference)
        #expect(calendar.isDate(result.draft.startDate!, inSameDayAs: day(2026, 7, 23)))
        #expect(time(result.draft.startDate!) == (8, 0))
    }

    @Test func notesAndPriority() {
        let result = parser.parse("task file taxes friday !! note: use new accountant", referenceDate: reference)
        let draft = result.draft
        #expect(draft.isTask)
        #expect(draft.priority == 5)
        #expect(draft.notes == "use new accountant")
        #expect(draft.title == "file taxes")
    }

    @Test func recurrenceEveryTwoWeeks() {
        let result = parser.parse("Payday every 2 weeks", referenceDate: reference)
        #expect(result.draft.recurrence?.frequency == .weekly)
        #expect(result.draft.recurrence?.interval == 2)
    }

    @Test func tokensCoverParsedFragments() {
        let input = "Lunch tomorrow at 1pm"
        let result = parser.parse(input, referenceDate: reference)
        let kinds = Set(result.tokens.map(\.kind))
        #expect(kinds.contains(.date))
        #expect(kinds.contains(.time))
    }

    @Test func plainTitleHasNoDates() {
        let result = parser.parse("Read a book", referenceDate: reference)
        #expect(result.draft.title == "Read a book")
        #expect(result.draft.startDate == nil)
    }
}

@MainActor
struct TimedEventLayoutTests {
    private func item(_ title: String, start: Double, end: Double) -> CalendarItem {
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        return CalendarItem(
            id: title, kind: .event, title: title, calendarID: "c", calendarColor: .red,
            startDate: base.addingTimeInterval(start * 3600),
            endDate: base.addingTimeInterval(end * 3600),
            isAllDay: false, location: nil, locationDetails: nil, notes: nil, url: nil,
            hasAlarms: false, alarmOffsetsMinutes: [], hasRecurrence: false, isCompleted: false, priority: 0,
            attendeeNames: [], organizerName: nil, conferenceURL: nil
        )
    }

    @Test func overlappingEventsShareColumns() {
        let placements = TimedEventLayout.placements(for: [
            item("A", start: 0, end: 2),
            item("B", start: 1, end: 3),
            item("C", start: 4, end: 5),
        ])
        let byTitle = Dictionary(uniqueKeysWithValues: placements.map { ($0.item.title, $0) })
        #expect(byTitle["A"]?.columnCount == 2)
        #expect(byTitle["B"]?.columnCount == 2)
        #expect(byTitle["A"]?.column != byTitle["B"]?.column)
        #expect(byTitle["C"]?.columnCount == 1)
    }
}
