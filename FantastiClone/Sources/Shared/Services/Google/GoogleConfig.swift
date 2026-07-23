import Foundation

/// OAuth and API configuration for Google Calendar.
///
/// The client ID comes from `GIDClientID` in Info.plist. Create an "iOS" OAuth
/// client in the Google Cloud Console and paste its ID there. The redirect URI
/// and callback scheme are derived from the client ID (reversed), which is the
/// convention Google uses for installed apps.
enum GoogleConfig {
    static var clientID: String {
        (Bundle.main.object(forInfoDictionaryKey: "GIDClientID") as? String ?? "")
            .trimmingCharacters(in: .whitespaces)
    }

    static var isConfigured: Bool { !clientID.isEmpty }

    /// The reversed client ID, used as the custom URL scheme for the OAuth callback.
    static var callbackScheme: String {
        clientID.split(separator: ".").reversed().joined(separator: ".")
    }

    static var redirectURI: String {
        "\(callbackScheme):/oauth2redirect"
    }

    static let scopes = [
        "https://www.googleapis.com/auth/calendar",
        "openid",
        "email",
    ]

    static let authEndpoint = URL(string: "https://accounts.google.com/o/oauth2/v2/auth")!
    static let tokenEndpoint = URL(string: "https://oauth2.googleapis.com/token")!
    static let userInfoEndpoint = URL(string: "https://openidconnect.googleapis.com/v1/userinfo")!
    static let apiBase = URL(string: "https://www.googleapis.com/calendar/v3")!
}

enum GoogleError: LocalizedError {
    case notConfigured
    case notSignedIn
    case authorizationFailed
    case tokenExchangeFailed
    case api(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            "Google isn't configured. Add your OAuth client ID (GIDClientID) in Info.plist."
        case .notSignedIn:
            "You're not signed in to Google."
        case .authorizationFailed:
            "Google sign-in was cancelled or failed."
        case .tokenExchangeFailed:
            "Could not complete Google sign-in."
        case .api(let message):
            "Google Calendar error: \(message)"
        }
    }
}
