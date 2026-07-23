import Foundation

/// The app group shared between the main app and the widget extension.
/// Persisting settings and calendar sets here lets widgets honor the same
/// preferences (active calendar set, weather city, etc.).
enum AppGroup {
    static let identifier = "group.com.dylanelliott.FantastiClone"
}

extension UserDefaults {
    /// Shared suite, falling back to `.standard` if the app group is unavailable.
    static let shared = UserDefaults(suiteName: AppGroup.identifier) ?? .standard
}
