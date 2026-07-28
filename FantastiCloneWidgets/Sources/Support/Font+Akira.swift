import SwiftUI

extension Font {
    /// Akira Expanded is the app's display typeface. The single supplied face is
    /// intentionally used at every weight for a consistently bold interface.
    static func akira(_ style: TextStyle) -> Font {
        let size: CGFloat = switch style {
        case .largeTitle: 34
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .headline, .body: 17
        case .callout: 16
        case .subheadline: 15
        case .footnote: 13
        case .caption: 12
        case .caption2: 11
        @unknown default: 17
        }
        return .custom("AkiraExpanded-SuperBold", size: size, relativeTo: style)
    }

    static func akira(size: CGFloat) -> Font {
        .custom("AkiraExpanded-SuperBold", size: size)
    }
}
