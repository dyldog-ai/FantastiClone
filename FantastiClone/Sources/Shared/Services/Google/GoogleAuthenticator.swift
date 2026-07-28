import AuthenticationServices
import Foundation

/// Drives the OAuth 2.0 authorization-code-with-PKCE flow and keeps a valid
/// access token available, refreshing it as needed. The refresh token lives in
/// the Keychain so sign-in survives relaunches.
@MainActor
final class GoogleAuthenticator: NSObject {
    /// The Keychain account under which this authenticator's refresh token is
    /// stored. Each Google account uses a distinct key so several can coexist.
    private let refreshTokenKey: String

    init(refreshTokenKey: String) {
        self.refreshTokenKey = refreshTokenKey
        super.init()
    }

    private var accessToken: String?
    private var expiry: Date?
    private var webSession: ASWebAuthenticationSession?
    /// Captured on the main actor before the session starts. ASWebAuthenticationSession
    /// may request the anchor from a background XPC queue (notably on macOS), so we can't
    /// touch the app's windows there — we hand back this precomputed value instead.
    private nonisolated(unsafe) var presentationAnchor: ASPresentationAnchor?

    var hasStoredSession: Bool {
        KeychainStore.get(refreshTokenKey) != nil
    }

    func signOut() {
        KeychainStore.delete(refreshTokenKey)
        accessToken = nil
        expiry = nil
    }

    // MARK: - Interactive sign-in

    func signIn() async throws {
        guard GoogleConfig.isConfigured else { throw GoogleError.notConfigured }
        let verifier = PKCE.makeVerifier()
        let challenge = PKCE.challenge(for: verifier)

        var components = URLComponents(url: GoogleConfig.authEndpoint, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: GoogleConfig.clientID),
            URLQueryItem(name: "redirect_uri", value: GoogleConfig.redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: GoogleConfig.scopes.joined(separator: " ")),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "access_type", value: "offline"),
            URLQueryItem(name: "prompt", value: "consent"),
        ]

        let callbackURL = try await presentWebSession(url: components.url!)
        guard let code = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "code" })?.value else {
            throw GoogleError.authorizationFailed
        }
        try await exchangeCode(code, verifier: verifier)
    }

    private func presentWebSession(url: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(
                url: url, callbackURLScheme: GoogleConfig.callbackScheme
            ) { @Sendable callbackURL, error in
                // Delivered on a background XPC queue (macOS), so this must run
                // non-isolated; otherwise the main-actor executor check traps.
                if let callbackURL {
                    continuation.resume(returning: callbackURL)
                } else if let error = error as? ASWebAuthenticationSessionError,
                          error.code == .canceledLogin {
                    continuation.resume(throwing: GoogleError.authorizationFailed)
                } else {
                    continuation.resume(throwing: error ?? GoogleError.authorizationFailed)
                }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            presentationAnchor = Self.makeAnchor()
            webSession = session
            if !session.start() {
                continuation.resume(throwing: GoogleError.authorizationFailed)
            }
        }
    }

    // MARK: - Token exchange & refresh

    private func exchangeCode(_ code: String, verifier: String) async throws {
        let form = [
            "client_id": GoogleConfig.clientID,
            "code": code,
            "code_verifier": verifier,
            "grant_type": "authorization_code",
            "redirect_uri": GoogleConfig.redirectURI,
        ]
        let response = try await postToken(form: form)
        apply(response)
        if let refresh = response.refresh_token {
            KeychainStore.set(refresh, for: refreshTokenKey)
        }
        let granted = response.scope ?? "(none)"
        print("[Google] granted scopes: \(granted)")
        if !granted.contains("auth/calendar") {
            print("[Google] WARNING: calendar scope not granted — enable the Calendar API and add the scope to the OAuth consent screen, then sign out and reconnect.")
        }
    }

    /// Returns a valid access token, refreshing with the stored refresh token if needed.
    func validAccessToken() async throws -> String {
        if let accessToken, let expiry, expiry > Date.now.addingTimeInterval(60) {
            return accessToken
        }
        guard let refresh = KeychainStore.get(refreshTokenKey) else {
            throw GoogleError.notSignedIn
        }
        let form = [
            "client_id": GoogleConfig.clientID,
            "refresh_token": refresh,
            "grant_type": "refresh_token",
        ]
        let response = try await postToken(form: form)
        apply(response)
        guard let token = accessToken else { throw GoogleError.tokenExchangeFailed }
        return token
    }

    private func apply(_ response: TokenResponse) {
        accessToken = response.access_token
        expiry = Date.now.addingTimeInterval(TimeInterval(response.expires_in ?? 3600))
    }

    private func postToken(form: [String: String]) async throws -> TokenResponse {
        var request = URLRequest(url: GoogleConfig.tokenEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = form
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .urlQueryValueAllowed) ?? $0.value)" }
            .joined(separator: "&")
            .data(using: .utf8)
        let (data, urlResponse) = try await URLSession.shared.data(for: request)
        guard (urlResponse as? HTTPURLResponse)?.statusCode == 200 else {
            throw GoogleError.tokenExchangeFailed
        }
        return try JSONDecoder().decode(TokenResponse.self, from: data)
    }

    private struct TokenResponse: Decodable {
        let scope: String?
        let access_token: String
        let expires_in: Int?
        let refresh_token: String?
        let id_token: String?
    }
}

extension GoogleAuthenticator {
    /// Resolves the window to anchor the auth sheet to. Must run on the main actor.
    @MainActor
    static func makeAnchor() -> ASPresentationAnchor {
        #if os(macOS)
        return NSApplication.shared.keyWindow ?? NSApplication.shared.windows.first ?? ASPresentationAnchor()
        #else
        let scene = UIApplication.shared.connectedScenes.first { $0.activationState == .foregroundActive } as? UIWindowScene
        return scene?.keyWindow ?? ASPresentationAnchor()
        #endif
    }
}

extension GoogleAuthenticator: ASWebAuthenticationPresentationContextProviding {
    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        // Called by the framework on an arbitrary queue (a background XPC queue on
        // macOS), so we return the anchor captured on the main actor at start time
        // rather than touching the window hierarchy here.
        presentationAnchor ?? ASPresentationAnchor()
    }
}

extension CharacterSet {
    /// Allowed characters for a form-URL-encoded value.
    static let urlQueryValueAllowed: CharacterSet = {
        var set = CharacterSet.alphanumerics
        set.insert(charactersIn: "-._~")
        return set
    }()
}
