import MapKit

/// Finds nearby map results for the event editor without persisting MapKit objects.
@MainActor
@Observable
final class LocationSearchService {
    private(set) var results: [EventLocation] = []
    private(set) var isSearching = false

    func search(for query: String) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            results = []
            return
        }

        isSearching = true
        defer { isSearching = false }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = trimmed
        let response = try? await MKLocalSearch(request: request).start()
        guard !Task.isCancelled else { return }
        results = (response?.mapItems ?? []).compactMap(EventLocation.init(mapItem:))
    }

    func clear() {
        results = []
    }
}

private extension EventLocation {
    init?(mapItem: MKMapItem) {
        let coordinate = mapItem.placemark.coordinate
        guard CLLocationCoordinate2DIsValid(coordinate) else { return nil }
        let name = mapItem.name?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let name, !name.isEmpty else { return nil }
        self.init(
            name: name,
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            formattedAddress: mapItem.placemark.title?.nilIfEmpty
        )
    }
}
