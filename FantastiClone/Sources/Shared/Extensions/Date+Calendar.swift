import Foundation

extension Date {
    func startOfDay(_ calendar: Calendar = .current) -> Date {
        calendar.startOfDay(for: self)
    }

    func isSameDay(as other: Date, _ calendar: Calendar = .current) -> Bool {
        calendar.isDate(self, inSameDayAs: other)
    }

    func adding(days: Int, _ calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: days, to: self) ?? self
    }

    func adding(months: Int, _ calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .month, value: months, to: self) ?? self
    }

    func startOfMonth(_ calendar: Calendar = .current) -> Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: self)) ?? self
    }

    func startOfWeek(_ calendar: Calendar = .current) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: self)?.start ?? self
    }
}

extension DateFormatter {
    static func cached(format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = format
        return formatter
    }
}
