import SwiftUI

/// Multi-select weekday control for weekly EventKit recurrence rules.
struct WeekdayPicker: View {
    @Binding var selectedDays: [Int]

    private static let weekdays: [(number: Int, shortName: String, fullName: String)] = [
        (1, "S", "Sunday"),
        (2, "M", "Monday"),
        (3, "T", "Tuesday"),
        (4, "W", "Wednesday"),
        (5, "T", "Thursday"),
        (6, "F", "Friday"),
        (7, "S", "Saturday"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Repeats On")
            HStack(spacing: 4) {
                ForEach(Self.weekdays, id: \.number) { weekday in
                    Button {
                        toggle(weekday.number)
                    } label: {
                        Text(weekday.shortName)
                            .font(.akira(.caption))
                            .frame(width: 44, height: 44)
                            .foregroundStyle(selectedDays.contains(weekday.number) ? Color.white : Color.primary)
                            .background {
                                Circle()
                                    .fill(selectedDays.contains(weekday.number) ? Color.fantastical : .clear)
                            }
                    }
                    .buttonStyle(.plain)
                    .contentShape(Circle())
                    .accessibilityLabel(weekday.fullName)
                    .accessibilityValue(selectedDays.contains(weekday.number) ? "Selected" : "Not selected")
                    .accessibilityHint("Double tap to \(selectedDays.contains(weekday.number) ? "remove" : "add") this day")
                }
            }
        }
    }

    private func toggle(_ day: Int) {
        if let index = selectedDays.firstIndex(of: day) {
            selectedDays.remove(at: index)
        } else {
            selectedDays.append(day)
            selectedDays.sort()
        }
    }
}
