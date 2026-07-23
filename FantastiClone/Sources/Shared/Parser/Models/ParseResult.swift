import Foundation

/// The outcome of parsing a natural language phrase into a structured draft.
struct ParseResult {
    var draft: EventDraft
    var tokens: [ParsedToken]
    /// The raw name typed after "/" so the UI can resolve it to a real calendar.
    var calendarKeyword: String?
}
