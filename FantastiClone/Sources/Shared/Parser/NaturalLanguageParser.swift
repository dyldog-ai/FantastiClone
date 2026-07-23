import Foundation

/// Fantastical-style natural language parsing: turns phrases like
/// "Lunch with Alex tomorrow at 1pm at Cafe Rio /work alert 10 minutes repeat weekly"
/// into a structured `EventDraft` plus highlight tokens.
struct NaturalLanguageParser {
    var calendar: Calendar = .current
    var defaultEventDurationMinutes: Int = 60

    private static let weekdayNames: [(names: [String], weekday: Int)] = [
        (["sunday", "sun"], 1),
        (["monday", "mon"], 2),
        (["tuesday", "tues", "tue"], 3),
        (["wednesday", "weds", "wed"], 4),
        (["thursday", "thurs", "thur", "thu"], 5),
        (["friday", "fri"], 6),
        (["saturday", "sat"], 7),
    ]

    private static let monthNames: [(names: [String], month: Int)] = [
        (["january", "jan"], 1), (["february", "feb"], 2), (["march", "mar"], 3),
        (["april", "apr"], 4), (["may"], 5), (["june", "jun"], 6),
        (["july", "jul"], 7), (["august", "aug"], 8), (["september", "sept", "sep"], 9),
        (["october", "oct"], 10), (["november", "nov"], 11), (["december", "dec"], 12),
    ]

    private static var weekdayPattern: String {
        weekdayNames.flatMap(\.names).joined(separator: "|")
    }

    private static var monthPattern: String {
        monthNames.flatMap(\.names).joined(separator: "|")
    }

    func parse(_ text: String, referenceDate: Date = .now) -> ParseResult {
        let masked = MaskedText(text)
        var draft = EventDraft()
        var calendarKeyword: String?

        parseTaskKeyword(masked, into: &draft)
        parseNote(masked, into: &draft)
        parseCalendarKeyword(masked, keyword: &calendarKeyword)
        parsePriority(masked, into: &draft)
        parseURL(masked, into: &draft)
        parseAlert(masked, into: &draft)
        parseRecurrence(masked, into: &draft, referenceDate: referenceDate)

        var explicitDate: Date?
        var explicitTime: (hour: Int, minute: Int)?
        var endTime: (hour: Int, minute: Int)?
        var durationMinutes: Int?
        var isAllDay = false

        parseAllDay(masked, found: &isAllDay)
        parseDuration(masked, minutes: &durationMinutes)
        parseDate(masked, referenceDate: referenceDate, date: &explicitDate, time: &explicitTime)
        parseTimeRange(masked, start: &explicitTime, end: &endTime)
        parseLocation(masked, into: &draft)
        parseInvitees(masked, into: &draft)

        resolveDates(
            into: &draft,
            referenceDate: referenceDate,
            explicitDate: explicitDate,
            startTime: explicitTime,
            endTime: endTime,
            durationMinutes: durationMinutes,
            allDay: isAllDay
        )

        draft.title = masked.remainingTitle
        return ParseResult(draft: draft, tokens: masked.tokens, calendarKeyword: calendarKeyword)
    }

    // MARK: - Individual rules

    private func parseTaskKeyword(_ masked: MaskedText, into draft: inout EventDraft) {
        guard let match = masked.firstMatch(of: #"^\s*(task|todo|to-do|reminder|remind me to)\b"#) else { return }
        draft.kind = .task
        masked.consume(match.range, as: .taskKeyword)
    }

    private func parseNote(_ masked: MaskedText, into draft: inout EventDraft) {
        guard let match = masked.firstMatch(of: #"(?:^|\s)(?:note:|//)\s*(.+)$"#) else { return }
        draft.notes = masked.text(at: match.range(at: 1)).trimmingCharacters(in: .whitespaces)
        masked.consume(match.range, as: .note)
    }

    private func parseCalendarKeyword(_ masked: MaskedText, keyword: inout String?) {
        guard let match = masked.firstMatch(of: #"(?:^|\s)/([\p{L}\p{N}]+)"#) else { return }
        keyword = masked.text(at: match.range(at: 1))
        masked.consume(match.range, as: .calendar)
    }

    private func parsePriority(_ masked: MaskedText, into draft: inout EventDraft) {
        guard let match = masked.firstMatch(of: #"(?:^|\s)(!{1,3})(?=\s|$)"#) else { return }
        switch masked.text(at: match.range(at: 1)).count {
        case 3: draft.priority = 1
        case 2: draft.priority = 5
        default: draft.priority = 9
        }
        masked.consume(match.range, as: .priority)
    }

    private func parseURL(_ masked: MaskedText, into draft: inout EventDraft) {
        guard let match = masked.firstMatch(of: #"https?://\S+"#) else { return }
        draft.url = URL(string: masked.text(at: match.range))
        masked.consume(match.range, as: .url)
    }

    private func parseAlert(_ masked: MaskedText, into draft: inout EventDraft) {
        let pattern = #"(?:with\s+)?(?:alert|alarm|remind(?:er)?(?:\s+me)?)\s+(\d+)\s*(minutes?|mins?|m|hours?|hrs?|h|days?|d)(?:\s+(?:before|early|prior))?"#
        if let match = masked.firstMatch(of: pattern) {
            let value = Int(masked.text(at: match.range(at: 1))) ?? 0
            let unit = masked.text(at: match.range(at: 2)).lowercased()
            let minutes: Int = if unit.hasPrefix("h") {
                value * 60
            } else if unit.hasPrefix("d") {
                value * 60 * 24
            } else {
                value
            }
            draft.alarmOffsetsMinutes = [minutes]
            masked.consume(match.range, as: .alert)
        } else if let match = masked.firstMatch(of: #"with\s+alert"#) {
            draft.alarmOffsetsMinutes = [0]
            masked.consume(match.range, as: .alert)
        }
    }

    private func parseRecurrence(_ masked: MaskedText, into draft: inout EventDraft, referenceDate: Date) {
        // "until <month day>" attaches an end date to a rule parsed below.
        var endDate: Date?
        let untilPattern = #"(?:until|through|thru)\s+((?:\#(Self.monthPattern))\s+\d{1,2}|\d{1,2}/\d{1,2}(?:/\d{2,4})?)"#
        if let match = masked.firstMatch(of: untilPattern) {
            endDate = parseExplicitDate(masked.text(at: match.range(at: 1)), referenceDate: referenceDate)
            if endDate != nil {
                masked.consume(match.range, as: .recurrence)
            }
        }

        var recurrence: EventDraft.Recurrence?

        if let match = masked.firstMatch(of: #"every\s+(other\s+)?(day|week|month|year)s?\b"#) {
            let unit = masked.text(at: match.range(at: 2)).lowercased()
            let interval = masked.text(at: match.range(at: 1)).isEmpty ? 1 : 2
            recurrence = .init(frequency: frequency(forUnit: unit), interval: interval)
            masked.consume(match.range, as: .recurrence)
        } else if let match = masked.firstMatch(of: #"every\s+(\d+)\s+(days?|weeks?|months?|years?)\b"#) {
            let interval = Int(masked.text(at: match.range(at: 1))) ?? 1
            let unit = masked.text(at: match.range(at: 2)).lowercased()
            recurrence = .init(frequency: frequency(forUnit: unit), interval: interval)
            masked.consume(match.range, as: .recurrence)
        } else if let match = masked.firstMatch(of: #"every\s+weekday\b"#) {
            recurrence = .init(frequency: .weekly, daysOfTheWeek: [2, 3, 4, 5, 6])
            masked.consume(match.range, as: .recurrence)
        } else if let match = masked.firstMatch(
            of: #"every\s+((?:\#(Self.weekdayPattern))(?:(?:\s*,\s*|\s+and\s+)(?:\#(Self.weekdayPattern)))*)"#
        ) {
            let names = masked.text(at: match.range(at: 1))
                .lowercased()
                .components(separatedBy: CharacterSet(charactersIn: ", "))
                .filter { !$0.isEmpty && $0 != "and" }
            let days = names.compactMap(weekdayNumber(for:))
            if !days.isEmpty {
                recurrence = .init(frequency: .weekly, daysOfTheWeek: days.sorted())
                masked.consume(match.range, as: .recurrence)
            }
        } else if let match = masked.firstMatch(of: #"\b(daily|weekly|biweekly|fortnightly|monthly|yearly|annually)\b"#) {
            switch masked.text(at: match.range(at: 1)).lowercased() {
            case "daily": recurrence = .init(frequency: .daily)
            case "weekly": recurrence = .init(frequency: .weekly)
            case "biweekly", "fortnightly": recurrence = .init(frequency: .weekly, interval: 2)
            case "monthly": recurrence = .init(frequency: .monthly)
            default: recurrence = .init(frequency: .yearly)
            }
            masked.consume(match.range, as: .recurrence)
        }

        if var rule = recurrence {
            rule.endDate = endDate
            draft.recurrence = rule
            // "repeat(s)" connector word, e.g. "repeat weekly".
            if let repeatMatch = masked.firstMatch(of: #"\brepeat(?:s|ing)?\b"#) {
                masked.consume(repeatMatch.range, as: .recurrence)
            }
        }
    }

    private func frequency(forUnit unit: String) -> EventDraft.Recurrence.Frequency {
        if unit.hasPrefix("day") { .daily }
        else if unit.hasPrefix("week") { .weekly }
        else if unit.hasPrefix("month") { .monthly }
        else { .yearly }
    }

    private func weekdayNumber(for name: String) -> Int? {
        Self.weekdayNames.first { $0.names.contains(name.lowercased()) }?.weekday
    }

    private func monthNumber(for name: String) -> Int? {
        Self.monthNames.first { $0.names.contains(name.lowercased()) }?.month
    }

    private func parseAllDay(_ masked: MaskedText, found: inout Bool) {
        guard let match = masked.firstMatch(of: #"\ball[- ]day\b"#) else { return }
        found = true
        masked.consume(match.range, as: .time)
    }

    private func parseDuration(_ masked: MaskedText, minutes: inout Int?) {
        guard let match = masked.firstMatch(of: #"for\s+(\d+(?:\.\d+)?)\s*(hours?|hrs?|h|minutes?|mins?|m)\b"#) else { return }
        let value = Double(masked.text(at: match.range(at: 1))) ?? 0
        let unit = masked.text(at: match.range(at: 2)).lowercased()
        minutes = unit.hasPrefix("h") ? Int(value * 60) : Int(value)
        masked.consume(match.range, as: .duration)
    }

    // MARK: - Dates

    private func parseDate(
        _ masked: MaskedText,
        referenceDate: Date,
        date: inout Date?,
        time: inout (hour: Int, minute: Int)?
    ) {
        let today = calendar.startOfDay(for: referenceDate)

        // Relative words.
        if let match = masked.firstMatch(of: #"\b(day after tomorrow|tomorrow|tmrw?|today|tonight|yesterday)\b"#) {
            switch masked.text(at: match.range(at: 1)).lowercased() {
            case "day after tomorrow": date = today.adding(days: 2, calendar)
            case "today": date = today
            case "tonight":
                date = today
                if time == nil { time = (20, 0) }
            case "yesterday": date = today.adding(days: -1, calendar)
            default: date = today.adding(days: 1, calendar)
            }
            masked.consume(match.range, as: .date)
        }

        // "in 3 days/weeks/months".
        if date == nil, let match = masked.firstMatch(of: #"\bin\s+(\d+)\s+(days?|weeks?|months?|years?)\b"#) {
            let value = Int(masked.text(at: match.range(at: 1))) ?? 0
            let unit = masked.text(at: match.range(at: 2)).lowercased()
            let component: Calendar.Component = if unit.hasPrefix("day") { .day }
                else if unit.hasPrefix("week") { .weekOfYear }
                else if unit.hasPrefix("month") { .month }
                else { .year }
            date = calendar.date(byAdding: component, value: value, to: today)
            masked.consume(match.range, as: .date)
        }

        // "next week/month/year".
        if date == nil, let match = masked.firstMatch(of: #"\bnext\s+(week|month|year)\b"#) {
            switch masked.text(at: match.range(at: 1)).lowercased() {
            case "week": date = today.startOfWeek(calendar).adding(days: 7, calendar)
            case "month": date = today.startOfMonth(calendar).adding(months: 1, calendar)
            default: date = calendar.date(byAdding: .year, value: 1, to: today)
            }
            masked.consume(match.range, as: .date)
        }

        // Weekday names, optionally prefixed with on/this/next.
        if date == nil {
            let pattern = #"\b(?:(on|this|next)\s+)?(\#(Self.weekdayPattern))\b"#
            if let match = masked.firstMatch(of: pattern),
               let weekday = weekdayNumber(for: masked.text(at: match.range(at: 2))) {
                let prefix = masked.text(at: match.range(at: 1)).lowercased()
                var resolved = nextOccurrence(of: weekday, after: today, includeToday: prefix == "this")
                if prefix == "next" {
                    resolved = resolved.adding(days: 7, calendar)
                }
                date = resolved
                masked.consume(match.range, as: .date)
            }
        }

        // Month + day ("June 5", "5th of June", "June 5 2027").
        if date == nil {
            let monthDay = #"\b(?:on\s+)?(\#(Self.monthPattern))\s+(\d{1,2})(?:st|nd|rd|th)?(?:,?\s+(\d{4}))?\b"#
            let dayMonth = #"\b(?:on\s+)?(?:the\s+)?(\d{1,2})(?:st|nd|rd|th)?\s+(?:of\s+)?(\#(Self.monthPattern))(?:,?\s+(\d{4}))?\b"#
            if let match = masked.firstMatch(of: monthDay),
               let month = monthNumber(for: masked.text(at: match.range(at: 1))),
               let day = Int(masked.text(at: match.range(at: 2))) {
                date = resolveMonthDay(
                    month: month, day: day,
                    year: Int(masked.text(at: match.range(at: 3))),
                    referenceDate: today
                )
                if date != nil { masked.consume(match.range, as: .date) }
            } else if let match = masked.firstMatch(of: dayMonth),
                      let day = Int(masked.text(at: match.range(at: 1))),
                      let month = monthNumber(for: masked.text(at: match.range(at: 2))) {
                date = resolveMonthDay(
                    month: month, day: day,
                    year: Int(masked.text(at: match.range(at: 3))),
                    referenceDate: today
                )
                if date != nil { masked.consume(match.range, as: .date) }
            }
        }

        // ISO and slash dates.
        if date == nil, let match = masked.firstMatch(of: #"\b(\d{4})-(\d{2})-(\d{2})\b"#) {
            var components = DateComponents()
            components.year = Int(masked.text(at: match.range(at: 1)))
            components.month = Int(masked.text(at: match.range(at: 2)))
            components.day = Int(masked.text(at: match.range(at: 3)))
            date = calendar.date(from: components)
            if date != nil { masked.consume(match.range, as: .date) }
        }
        if date == nil, let match = masked.firstMatch(of: #"\b(?:on\s+)?(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?\b"#) {
            let first = Int(masked.text(at: match.range(at: 1))) ?? 0
            let second = Int(masked.text(at: match.range(at: 2))) ?? 0
            var year = Int(masked.text(at: match.range(at: 3)))
            if let rawYear = year, rawYear < 100 { year = rawYear + 2000 }
            // Respect locale-ish ambiguity: treat first number as month when valid (US style).
            let month = first <= 12 ? first : second
            let day = first <= 12 ? second : first
            date = resolveMonthDay(month: month, day: day, year: year, referenceDate: today)
            if date != nil { masked.consume(match.range, as: .date) }
        }

        // Bare ordinals: "the 21st".
        if date == nil, let match = masked.firstMatch(of: #"\b(?:on\s+)?the\s+(\d{1,2})(?:st|nd|rd|th)\b"#) {
            if let day = Int(masked.text(at: match.range(at: 1))) {
                let currentDay = calendar.component(.day, from: today)
                let month = today.startOfMonth(calendar)
                var resolved = calendar.date(byAdding: .day, value: day - 1, to: month)
                if day < currentDay {
                    resolved = resolved.map { $0.adding(months: 1, calendar) }
                }
                date = resolved
                if date != nil { masked.consume(match.range, as: .date) }
            }
        }

        // Time-of-day words attached to the date: "tomorrow morning".
        if let match = masked.firstMatch(of: #"\b(morning|afternoon|evening|night)\b"#), date != nil || time != nil {
            if time == nil {
                switch masked.text(at: match.range(at: 1)).lowercased() {
                case "morning": time = (9, 0)
                case "afternoon": time = (14, 0)
                case "evening": time = (18, 0)
                default: time = (20, 0)
                }
            }
            masked.consume(match.range, as: .time)
        }
    }

    private func nextOccurrence(of weekday: Int, after date: Date, includeToday: Bool) -> Date {
        let current = calendar.component(.weekday, from: date)
        var delta = (weekday - current + 7) % 7
        if delta == 0, !includeToday {
            delta = 7
        }
        return date.adding(days: delta, calendar)
    }

    private func resolveMonthDay(month: Int, day: Int, year: Int?, referenceDate: Date) -> Date? {
        guard (1...12).contains(month), (1...31).contains(day) else { return nil }
        var components = DateComponents()
        components.month = month
        components.day = day
        components.year = year ?? calendar.component(.year, from: referenceDate)
        guard var resolved = calendar.date(from: components) else { return nil }
        // No explicit year and the date already passed → assume next year.
        if year == nil, resolved < referenceDate {
            resolved = calendar.date(byAdding: .year, value: 1, to: resolved) ?? resolved
        }
        return resolved
    }

    /// Parses "until <date>" fragments found inside recurrence rules.
    private func parseExplicitDate(_ text: String, referenceDate: Date) -> Date? {
        let sub = MaskedText(text)
        var date: Date?
        var time: (hour: Int, minute: Int)?
        parseDate(sub, referenceDate: referenceDate, date: &date, time: &time)
        return date
    }

    // MARK: - Times

    private struct TimeMatch {
        let hour: Int
        let minute: Int
    }

    private func parseTimeRange(
        _ masked: MaskedText,
        start: inout (hour: Int, minute: Int)?,
        end: inout (hour: Int, minute: Int)?
    ) {
        let time = #"(?:(\d{1,2})(?::(\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)?|noon|midday|midnight)"#
        let rangePattern = #"\b(?:from\s+)?T\s*(?:-|–|—|to|until|till)\s*T\b"#
            .replacingOccurrences(of: "T", with: time)

        if let match = masked.firstMatch(of: rangePattern) {
            let text = masked.text(at: match.range)
            let startHour = masked.text(at: match.range(at: 1))
            let startRaw = resolveTime(
                hour: startHour,
                minute: masked.text(at: match.range(at: 2)),
                meridiem: masked.text(at: match.range(at: 3)),
                word: startHour.isEmpty ? text : nil
            )
            let endHour = masked.text(at: match.range(at: 4))
            let endRaw = resolveTime(
                hour: endHour,
                minute: masked.text(at: match.range(at: 5)),
                meridiem: masked.text(at: match.range(at: 6)),
                word: endHour.isEmpty ? text : nil
            )
            if var startTime = startRaw, var endTime = endRaw {
                // "3-4pm": borrow the meridiem from the end time.
                if masked.text(at: match.range(at: 3)).isEmpty,
                   !masked.text(at: match.range(at: 6)).isEmpty,
                   masked.text(at: match.range(at: 6)).lowercased().hasPrefix("p"),
                   startTime.hour < 12, startTime.hour <= endTime.hour % 12 {
                    startTime = TimeMatch(hour: startTime.hour + 12, minute: startTime.minute)
                }
                if endTime.hour < startTime.hour {
                    endTime = TimeMatch(hour: endTime.hour + 12, minute: endTime.minute)
                }
                start = (startTime.hour, startTime.minute)
                end = (endTime.hour, endTime.minute)
                masked.consume(match.range, as: .time)
                return
            }
        }

        guard start == nil else { return }

        // "at 3", "at 3:30pm", bare "3pm", "noon".
        let atPattern = #"\b(?:at\s+)?(?:(\d{1,2})(?::(\d{2}))\s*(am|pm|a\.m\.|p\.m\.)?|(\d{1,2})\s*(am|pm|a\.m\.|p\.m\.)|noon|midday|midnight)\b"#
        let bareAfterAt = #"\bat\s+(\d{1,2})(?::(\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)?\b"#

        if let match = masked.firstMatch(of: atPattern) {
            let text = masked.text(at: match.range)
            let hour = masked.text(at: match.range(at: 1)).nilIfEmpty ?? masked.text(at: match.range(at: 4))
            let minute = masked.text(at: match.range(at: 2))
            let meridiem = masked.text(at: match.range(at: 3)).nilIfEmpty ?? masked.text(at: match.range(at: 5))
            if let resolved = resolveTime(hour: hour, minute: minute, meridiem: meridiem, word: text) {
                start = (resolved.hour, resolved.minute)
                masked.consume(match.range, as: .time)
                return
            }
        }

        if let match = masked.firstMatch(of: bareAfterAt) {
            let hour = masked.text(at: match.range(at: 1))
            if let resolved = resolveTime(
                hour: hour,
                minute: masked.text(at: match.range(at: 2)),
                meridiem: masked.text(at: match.range(at: 3)),
                word: nil
            ) {
                start = (resolved.hour, resolved.minute)
                masked.consume(match.range, as: .time)
            }
        }
    }

    private func resolveTime(hour: String, minute: String, meridiem: String?, word: String?) -> TimeMatch? {
        if let word = word?.lowercased() {
            if word.contains("noon") || word.contains("midday") { return TimeMatch(hour: 12, minute: 0) }
            if word.contains("midnight") { return TimeMatch(hour: 0, minute: 0) }
        }
        guard var hourValue = Int(hour) else { return nil }
        let minuteValue = Int(minute) ?? 0
        guard (0...23).contains(hourValue), (0...59).contains(minuteValue) else { return nil }
        if let meridiem = meridiem?.lowercased().nilIfEmpty {
            if meridiem.hasPrefix("p"), hourValue < 12 {
                hourValue += 12
            } else if meridiem.hasPrefix("a"), hourValue == 12 {
                hourValue = 0
            }
        } else if hourValue <= 7, hourValue >= 1 {
            // "at 3" almost always means 3pm.
            hourValue += 12
        }
        return TimeMatch(hour: hourValue, minute: minuteValue)
    }

    // MARK: - Location & invitees

    private func parseLocation(_ masked: MaskedText, into draft: inout EventDraft) {
        // "at <place>" — anything after "at" that wasn't consumed as a time.
        let pattern = #"\b(?:at|@)\s+([\p{L}\p{N}][\p{L}\p{N}'\. -]*?)(?=\s+(?:with|every|for|from|at|on|note:)\b|\s*$|\s*/)"#
        guard let match = masked.firstMatch(of: pattern) else { return }
        let place = masked.text(at: match.range(at: 1)).trimmingCharacters(in: .whitespaces)
        guard !place.isEmpty else { return }
        draft.location = place
        masked.consume(match.range, as: .location)
    }

    private func parseInvitees(_ masked: MaskedText, into draft: inout EventDraft) {
        // "with Alex", "with Alex and Sam" — capitalized names only, so
        // "meeting with the team" keeps its title intact.
        let name = #"\p{Lu}[\p{L}'-]*"#
        let pattern = #"\bwith\s+(N(?:(?:\s*,\s*|\s+and\s+)N)*)"#.replacingOccurrences(of: "N", with: name)
        guard let match = masked.firstMatch(of: pattern) else { return }
        let names = masked.text(at: match.range(at: 1))
            .components(separatedBy: CharacterSet(charactersIn: ","))
            .flatMap { $0.components(separatedBy: " and ") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard !names.isEmpty else { return }
        draft.attendeeNames = names
        masked.consume(match.range, as: .invitee)
    }

    // MARK: - Assembly

    private func resolveDates(
        into draft: inout EventDraft,
        referenceDate: Date,
        explicitDate: Date?,
        startTime: (hour: Int, minute: Int)?,
        endTime: (hour: Int, minute: Int)?,
        durationMinutes: Int?,
        allDay: Bool
    ) {
        let baseDay = explicitDate ?? calendar.startOfDay(for: referenceDate)

        if allDay || (startTime == nil && explicitDate != nil) {
            // Date but no time → all-day. End stays inside the same day so
            // EventKit doesn't spill the event onto the next date.
            draft.isAllDay = true
            draft.startDate = baseDay
            draft.endDate = draft.isTask ? baseDay : baseDay.adding(days: 1, calendar).addingTimeInterval(-60)
            return
        }

        guard let startTime else {
            // Nothing parsed: leave dates empty so the UI can apply its own default.
            if explicitDate != nil {
                draft.isAllDay = true
                draft.startDate = baseDay
            }
            return
        }

        var start = calendar.date(
            bySettingHour: startTime.hour, minute: startTime.minute, second: 0, of: baseDay
        ) ?? baseDay
        // A time with no date that already passed today rolls to tomorrow.
        if explicitDate == nil, start < referenceDate {
            start = start.adding(days: 1, calendar)
        }
        draft.startDate = start

        if draft.isTask {
            draft.endDate = start
            return
        }

        if let endTime {
            var end = calendar.date(
                bySettingHour: endTime.hour, minute: endTime.minute, second: 0, of: start
            ) ?? start
            if end <= start {
                end = end.adding(days: 1, calendar)
            }
            draft.endDate = end
        } else {
            let duration = durationMinutes ?? defaultEventDurationMinutes
            draft.endDate = start.addingTimeInterval(TimeInterval(duration * 60))
        }
    }
}
