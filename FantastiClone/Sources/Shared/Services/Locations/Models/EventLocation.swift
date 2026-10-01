import CoreLocation
import Foundation

/// A searchable place attached to an event, including coordinates for maps and travel estimates.
struct EventLocation: Codable, Hashable, Sendable {
    let name: String
    let latitude: Double
    let longitude: Double
    let formattedAddress: String?

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
