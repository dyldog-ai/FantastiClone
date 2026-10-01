import Foundation

/// A predicted duration from the user's current location to an event location.
struct TravelTime: Identifiable, Hashable, Sendable {
    let mode: TravelMode
    let estimatedSeconds: TimeInterval

    var id: TravelMode { mode }
    var displayName: String { mode.displayName }
    var symbolName: String { mode.symbolName }

    var formattedDuration: String {
        Duration.seconds(estimatedSeconds).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }
}
