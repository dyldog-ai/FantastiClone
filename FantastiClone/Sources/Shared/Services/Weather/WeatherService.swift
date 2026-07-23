import CoreLocation
import Foundation

/// Fetches a 10-day forecast from the free Open-Meteo API (no key required)
/// for the city configured in settings, defaulting to the device's locale-free
/// fallback of Cupertino when no city is set.
@MainActor
@Observable
final class WeatherService {
    private(set) var forecastByDay: [Date: DayWeather] = [:]
    private(set) var resolvedCityName: String?
    private(set) var isLoading = false

    private let session: URLSession
    private var lastFetch: (city: String, date: Date)?

    init(session: URLSession = .shared) {
        self.session = session
    }

    func weather(on day: Date, calendar: Calendar = .current) -> DayWeather? {
        forecastByDay[calendar.startOfDay(for: day)]
    }

    func refresh(city: String, force: Bool = false) async {
        let city = city.trimmingCharacters(in: .whitespaces).nilIfEmpty ?? "Cupertino"
        if !force, let lastFetch, lastFetch.city == city,
           Date.now.timeIntervalSince(lastFetch.date) < 60 * 30 {
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            let location = try await geocode(city: city)
            let forecast = try await fetchForecast(
                latitude: location.latitude, longitude: location.longitude
            )
            resolvedCityName = location.name
            forecastByDay = Dictionary(
                uniqueKeysWithValues: forecast.map { (Calendar.current.startOfDay(for: $0.date), $0) }
            )
            lastFetch = (city, .now)
        } catch {
            // Weather is decorative; fail quietly and keep any previous data.
        }
    }

    // MARK: - Open-Meteo

    private struct GeocodeResponse: Decodable {
        struct Result: Decodable {
            let name: String
            let latitude: Double
            let longitude: Double
        }

        let results: [Result]?
    }

    private struct ForecastResponse: Decodable {
        struct Daily: Decodable {
            let time: [String]
            let weatherCode: [Int]
            let temperature2MMax: [Double]
            let temperature2MMin: [Double]

            enum CodingKeys: String, CodingKey {
                case time
                case weatherCode = "weather_code"
                case temperature2MMax = "temperature_2m_max"
                case temperature2MMin = "temperature_2m_min"
            }
        }

        let daily: Daily
    }

    private func geocode(city: String) async throws -> (name: String, latitude: Double, longitude: Double) {
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        components.queryItems = [
            URLQueryItem(name: "name", value: city),
            URLQueryItem(name: "count", value: "1"),
        ]
        let (data, _) = try await session.data(from: components.url!)
        let response = try JSONDecoder().decode(GeocodeResponse.self, from: data)
        guard let result = response.results?.first else {
            throw URLError(.resourceUnavailable)
        }
        return (result.name, result.latitude, result.longitude)
    }

    private func fetchForecast(latitude: Double, longitude: Double) async throws -> [DayWeather] {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(latitude)),
            URLQueryItem(name: "longitude", value: String(longitude)),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min"),
            URLQueryItem(name: "forecast_days", value: "10"),
            URLQueryItem(name: "timezone", value: TimeZone.current.identifier),
        ]
        let (data, _) = try await session.data(from: components.url!)
        let response = try JSONDecoder().decode(ForecastResponse.self, from: data)

        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "yyyy-MM-dd"
        dayFormatter.timeZone = .current

        return response.daily.time.indices.compactMap { index in
            guard let date = dayFormatter.date(from: response.daily.time[index]) else { return nil }
            return DayWeather(
                date: date,
                symbolName: Self.symbolName(forWeatherCode: response.daily.weatherCode[index]),
                highTemperature: Measurement(
                    value: response.daily.temperature2MMax[index], unit: .celsius
                ),
                lowTemperature: Measurement(
                    value: response.daily.temperature2MMin[index], unit: .celsius
                )
            )
        }
    }

    /// Maps WMO weather codes to SF Symbols.
    private static func symbolName(forWeatherCode code: Int) -> String {
        switch code {
        case 0: "sun.max"
        case 1, 2: "cloud.sun"
        case 3: "cloud"
        case 45, 48: "cloud.fog"
        case 51...57: "cloud.drizzle"
        case 61...67, 80...82: "cloud.rain"
        case 71...77, 85, 86: "cloud.snow"
        case 95...99: "cloud.bolt.rain"
        default: "cloud"
        }
    }
}
