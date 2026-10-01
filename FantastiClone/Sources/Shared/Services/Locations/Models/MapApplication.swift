import Foundation

/// The external maps app used when opening an event location.
enum MapApplication: String, CaseIterable, Identifiable {
    case appleMaps
    case googleMaps
    case waze

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .appleMaps: "Apple Maps"
        case .googleMaps: "Google Maps"
        case .waze: "Waze"
        }
    }

    func url(for location: EventLocation?, fallbackName: String) -> URL? {
        let query = location?.name ?? fallbackName
        let encodedQuery = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        let coordinate = location.map { "\($0.latitude),\($0.longitude)" } ?? encodedQuery

        switch self {
        case .appleMaps:
            if let location {
                return URL(string: "https://maps.apple.com/?q=\(encodedQuery)&ll=\(location.latitude),\(location.longitude)")
            }
            return URL(string: "https://maps.apple.com/?q=\(encodedQuery)")
        case .googleMaps:
            return URL(string: "https://www.google.com/maps/search/?api=1&query=\(coordinate)")
        case .waze:
            if let location {
                return URL(string: "https://waze.com/ul?ll=\(location.latitude)%2C\(location.longitude)&navigate=yes")
            }
            return URL(string: "https://waze.com/ul?q=\(encodedQuery)&navigate=yes")
        }
    }
}
