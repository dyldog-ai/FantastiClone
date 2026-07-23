import Foundation

/// Finds a video-call link inside an event's fields, mirroring the app's detector.
enum WidgetConferenceDetector {
    private static let hosts = [
        "zoom.us", "meet.google.com", "teams.microsoft.com", "teams.live.com",
        "webex.com", "facetime.apple.com", "gotomeeting.com", "gotomeet.me",
        "ringcentral.com", "whereby.com", "meet.jit.si", "bluejeans.com",
        "chime.aws", "hangouts.google.com", "skype.com", "join.skype.com",
    ]

    static func url(location: String?, notes: String?, url: URL?) -> URL? {
        if let url, isConference(url) { return url }
        for text in [location, notes].compactMap({ $0 }) {
            if let found = firstURL(in: text) { return found }
        }
        return nil
    }

    private static func isConference(_ url: URL) -> Bool {
        guard let host = url.host()?.lowercased() else { return false }
        let combined = host + url.path().lowercased()
        return hosts.contains { combined.contains($0) }
    }

    private static func firstURL(in text: String) -> URL? {
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let range = NSRange(text.startIndex..., in: text)
        return detector?.matches(in: text, range: range).compactMap(\.url).first(where: isConference)
    }
}
