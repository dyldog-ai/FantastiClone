import SwiftUI

/// The ⌘⇧T "Go to Date" sheet with a graphical picker.
struct GoToDateView: View {
    @Environment(AppModel.self) private var appModel
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date.now

    var body: some View {
        VStack(spacing: 12) {
            Text("Go to Date")
                .font(.akira(.headline))
            DatePicker("Date", selection: $date, displayedComponents: [.date])
                .datePickerStyle(.graphical)
                .labelsHidden()
            HStack {
                Button("Cancel") { dismiss() }
                Spacer()
                Button("Go") {
                    appModel.selectedDate = appModel.calendar.startOfDay(for: date)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 320)
        .onAppear { date = appModel.selectedDate }
    }
}
