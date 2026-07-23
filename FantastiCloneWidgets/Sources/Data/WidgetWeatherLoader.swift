import Foundation

/// Fetches today's forecast from Open-Meteo for the city configured in the app,
/// used by the weather-aware widgets. Best-effort: returns nil on any failure.
enum WidgetWeatherLoader {
    static func today() async -> WidgetWeather? {
        guard WidgetDefaults.showWeather else { return nil }
        let city = WidgetDefaults.weatherCity.isEmpty ? "Cupertino" : WidgetDefaults.weatherCity
        do {
            let location = try await geocode(city: city)
            return try await forecast(latitude: location.0, longitude: location.1)
        } catch {
            return nil
        }
    }

    private struct GeocodeResponse: Decodable {
        struct Result: Decodable { let latitude: Double; let longitude: Double }
        let results: [Result]?
    }

    private struct ForecastResponse: Decodable {
        struct Daily: Decodable {
            let weather_code: [Int]
            let temperature_2m_max: [Double]
            let temperature_2m_min: [Double]
        }
        let daily: Daily
    }

    private static func geocode(city: String) async throws -> (Double, Double) {
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        components.queryItems = [
            URLQueryItem(name: "name", value: city),
            URLQueryItem(name: "count", value: "1"),
        ]
        let (data, _) = try await URLSession.shared.data(from: components.url!)
        guard let result = try JSONDecoder().decode(GeocodeResponse.self, from: data).results?.first else {
            throw URLError(.resourceUnavailable)
        }
        return (result.latitude, result.longitude)
    }

    private static func forecast(latitude: Double, longitude: Double) async throws -> WidgetWeather {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(latitude)),
            URLQueryItem(name: "longitude", value: String(longitude)),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min"),
            URLQueryItem(name: "forecast_days", value: "1"),
            URLQueryItem(name: "timezone", value: TimeZone.current.identifier),
        ]
        let (data, _) = try await URLSession.shared.data(from: components.url!)
        let response = try JSONDecoder().decode(ForecastResponse.self, from: data)
        let formatter = MeasurementFormatter()
        formatter.numberFormatter.maximumFractionDigits = 0
        formatter.unitStyle = .short
        let high = Measurement(value: response.daily.temperature_2m_max[0], unit: UnitTemperature.celsius)
        let low = Measurement(value: response.daily.temperature_2m_min[0], unit: UnitTemperature.celsius)
        return WidgetWeather(
            symbolName: symbol(for: response.daily.weather_code[0]),
            high: formatter.string(from: high),
            low: formatter.string(from: low)
        )
    }

    private static func symbol(for code: Int) -> String {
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
