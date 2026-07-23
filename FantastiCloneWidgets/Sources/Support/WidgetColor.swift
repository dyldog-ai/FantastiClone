import SwiftUI

/// An RGB color captured from an EventKit calendar, safe to carry in a timeline entry.
struct WidgetRGB: Hashable, Sendable {
    var red: Double
    var green: Double
    var blue: Double

    var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue)
    }

    static let fantastical = WidgetRGB(red: 0.83, green: 0.24, blue: 0.18)

    init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// Extracts sRGB components from a `CGColor`, tolerating grayscale sources.
    init(cgColor: CGColor?) {
        guard let components = cgColor?.components, !components.isEmpty else {
            self = .fantastical
            return
        }
        if components.count >= 3 {
            self.init(red: components[0], green: components[1], blue: components[2])
        } else {
            let gray = components[0]
            self.init(red: gray, green: gray, blue: gray)
        }
    }
}

extension Color {
    static let fantastical = WidgetRGB.fantastical.color
}
