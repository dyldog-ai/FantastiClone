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
}
