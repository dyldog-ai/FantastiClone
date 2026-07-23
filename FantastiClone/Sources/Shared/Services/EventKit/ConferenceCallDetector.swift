import Foundation

/// Finds video conference links (Zoom, Meet, Teams, Webex, FaceTime, …) inside
/// an event's location, notes, or URL — mirroring Fantastical's call detection.
enum ConferenceCallDetector {
    private static let hostPatterns: [String] = [
        "zoom.us", "meet.google.com", "teams.microsoft.com", "teams.live.com",
        "webex.com", "facetime.apple.com", "gotomeeting.com", "gotomeet.me",
        "ringcentral.com", "whereby.com", "meet.jit.si", "bluejeans.com",
        "chime.aws", "around.co", "gather.town", "discord.gg", "discord.com",
        "slack.com/huddle", "hangouts.google.com", "skype.com", "join.skype.com",
        "workplace.com", "voov.com", "dingtalk.com", "lark.com", "zhumu.com",
    ]

    static func detectURL(location: String?, notes: String?, url: URL?) -> URL? {
        if let url, isConferenceURL(url) {
            return url
        }
        for text in [location, notes].compactMap({ $0 }) {
            if let found = firstConferenceURL(in: text) {
                return found
            }
        }
        return nil
    }

    static func isConferenceURL(_ url: URL) -> Bool {
        guard let host = url.host()?.lowercased() else { return false }
        let combined = host + url.path().lowercased()
        return hostPatterns.contains { combined.contains($0) }
    }

    private static func firstConferenceURL(in text: String) -> URL? {
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let range = NSRange(text.startIndex..., in: text)
        let matches = detector?.matches(in: text, range: range) ?? []
        return matches.compactMap(\.url).first(where: isConferenceURL)
    }
}
