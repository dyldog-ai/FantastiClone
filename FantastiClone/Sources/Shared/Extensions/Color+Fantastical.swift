import SwiftUI

extension Color {
    /// The signature Fantastical red used for branding, selection, and the "today" indicator.
    static let fantastical = Color(red: 0.83, green: 0.24, blue: 0.18)

    /// A slightly deeper red used for gradients in headers and the DayTicker.
    static let fantasticalDark = Color(red: 0.72, green: 0.17, blue: 0.13)

    #if os(macOS)
    static let appBackground = Color(nsColor: .windowBackgroundColor)
    static let cellBackground = Color(nsColor: .controlBackgroundColor)
    #else
    static let appBackground = Color(uiColor: .systemBackground)
    static let cellBackground = Color(uiColor: .secondarySystemBackground)
    #endif
}
