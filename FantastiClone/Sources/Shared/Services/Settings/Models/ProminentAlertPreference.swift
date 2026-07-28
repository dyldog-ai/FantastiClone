import Foundation

/// Whether a calendar or event overrides its parent prominent-alert setting.
enum ProminentAlertPreference: String, Codable, CaseIterable, Identifiable {
    case inherit
    case enabled
    case disabled

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .inherit: "Use Default"
        case .enabled: "Always Use"
        case .disabled: "Never Use"
        }
    }

    func displayName(inheriting defaultValue: ProminentAlertPreference?) -> String {
        guard self == .inherit, let defaultValue else { return displayName }
        return "Use Default (\(defaultValue.displayName))"
    }

    var symbolName: String {
        switch self {
        case .inherit: "bell.badge"
        case .enabled: "bell.badge.fill"
        case .disabled: "bell.slash"
        }
    }
}
