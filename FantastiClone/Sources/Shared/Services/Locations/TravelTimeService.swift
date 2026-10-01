import MapKit

/// Calculates route ETAs from the user's current location to an event location.
enum TravelTimeService {
    static func estimates(to location: EventLocation) async -> [TravelTime] {
        var estimates: [TravelTime] = []
        for mode in TravelMode.allCases {
            let request = MKDirections.Request()
            request.source = .forCurrentLocation()
            request.destination = MKMapItem(placemark: MKPlacemark(coordinate: location.coordinate))
            request.transportType = mode.directionsTransportType
            guard let response = try? await MKDirections(request: request).calculate(),
                  let route = response.routes.first,
                  route.expectedTravelTime > 0 else { continue }
            estimates.append(TravelTime(mode: mode, estimatedSeconds: route.expectedTravelTime))
        }
        return estimates
    }
}
