import Foundation

/// A fragment of the input string the parser understood, used to color-highlight
/// the input field the way Fantastical does while you type.
struct ParsedToken: Hashable {
    enum Kind: Hashable {
        case taskKeyword
        case date
        case time
        case duration
        case location
        case calendar
        case alert
        case recurrence
        case invitee
        case priority
        case note
        case url
    }

    let range: Range<String.Index>
    let kind: Kind
}
