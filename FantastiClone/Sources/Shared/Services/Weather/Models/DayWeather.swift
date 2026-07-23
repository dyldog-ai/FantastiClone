import Foundation

/// A single day's forecast shown in the DayTicker and calendar views.
struct DayWeather: Identifiable, Hashable {
    let date: Date
    let symbolName: String
    let highTemperature: Measurement<UnitTemperature>
    let lowTemperature: Measurement<UnitTemperature>

    var id: Date { date }

    var highText: String {
        Self.formatter.string(from: highTemperature)
    }

    var lowText: String {
        Self.formatter.string(from: lowTemperature)
    }

    private static let formatter: MeasurementFormatter = {
        let formatter = MeasurementFormatter()
        formatter.numberFormatter.maximumFractionDigits = 0
        formatter.unitStyle = .short
        return formatter
    }()
}
