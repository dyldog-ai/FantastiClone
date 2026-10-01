import CoreLocation
import EventKit

extension EventLocation {
    init?(structuredLocation: EKStructuredLocation?) {
        guard let structuredLocation,
              let coordinate = structuredLocation.geoLocation?.coordinate,
              CLLocationCoordinate2DIsValid(coordinate) else { return nil }
        let name = structuredLocation.title?.nilIfEmpty ?? "Location"
        self.init(name: name, latitude: coordinate.latitude, longitude: coordinate.longitude, formattedAddress: nil)
    }

    var eventKitStructuredLocation: EKStructuredLocation {
        let location = EKStructuredLocation(title: name)
        location.geoLocation = CLLocation(latitude: latitude, longitude: longitude)
        return location
    }
}
