import Foundation

/// Runs regexes over a string while blanking out already-consumed ranges,
/// so each phrase fragment is claimed by exactly one parsing rule.
/// Works in UTF-16 space (NSRange) so indices stay stable after masking.
final class MaskedText {
    let original: String
    private let masked: NSMutableString
    private(set) var consumed: [(range: NSRange, kind: ParsedToken.Kind)] = []

    init(_ text: String) {
        original = text
        masked = NSMutableString(string: text)
    }

    var fullRange: NSRange {
        NSRange(location: 0, length: masked.length)
    }

    func firstMatch(of pattern: String) -> NSTextCheckingResult? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            assertionFailure("Invalid pattern: \(pattern)")
            return nil
        }
        return regex.firstMatch(in: masked as String, range: fullRange)
    }

    func matches(of pattern: String) -> [NSTextCheckingResult] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            assertionFailure("Invalid pattern: \(pattern)")
            return []
        }
        return regex.matches(in: masked as String, range: fullRange)
    }

    func text(at range: NSRange) -> String {
        guard range.location != NSNotFound, range.length > 0 else { return "" }
        return masked.substring(with: range)
    }

    /// Marks a range as understood: records the token and blanks the characters.
    func consume(_ range: NSRange, as kind: ParsedToken.Kind) {
        guard range.location != NSNotFound, range.length > 0 else { return }
        consumed.append((range, kind))
        masked.replaceCharacters(in: range, with: String(repeating: " ", count: range.length))
    }

    /// Blanks a range without recording a token (for connector words like "on").
    func discard(_ range: NSRange) {
        guard range.location != NSNotFound, range.length > 0 else { return }
        masked.replaceCharacters(in: range, with: String(repeating: " ", count: range.length))
    }

    var tokens: [ParsedToken] {
        consumed.compactMap { entry in
            Range(entry.range, in: original).map { ParsedToken(range: $0, kind: entry.kind) }
        }
    }

    /// Whatever text no rule claimed — the event title.
    var remainingTitle: String {
        (masked as String)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters))
    }
}
