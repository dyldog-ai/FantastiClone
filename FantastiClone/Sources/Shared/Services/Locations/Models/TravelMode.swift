import MapKit

/// Transport options supported by MapKit route estimates.
enum TravelMode: CaseIterable, Hashable, Identifiable, Sendable {
    case driving
    case walking
    case transit

    var id: Self { self }

    var directionsTransportType: MKDirectionsTransportType {
        switch self {
        case .driving: .automobile
        case .walking: .walking
        case .transit: .transit
        }
    }

    var displayName: String {
        switch self {
        case .driving: "Drive"
        case .walking: "Walk"
        case .transit: "Transit"
        }
    }

    var symbolName: String {
        switch self {
        case .driving: "car.fill"
        case .walking: "figure.walk"
        case .transit: "bus.fill"
        }
    }
}
