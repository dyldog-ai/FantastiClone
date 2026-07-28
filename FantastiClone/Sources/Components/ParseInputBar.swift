import SwiftUI

/// Fantastical's signature input: type a phrase, watch it get understood live.
/// Shows a preview card of the parsed event beneath the field while typing.
struct ParseInputBar: View {
    @Environment(AppModel.self) private var appModel
    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            field
            if !text.isEmpty {
                ParsePreviewCard(result: parseResult)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.15), value: text.isEmpty)
    }

    private var parseResult: ParseResult {
        appModel.parser.parse(text)
    }

    private var field: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus.circle.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Color.fantastical)
            TextField("New Event or Task at 3pm...", text: $text)
                .textFieldStyle(.plain)
                .focused($isFocused)
                .onSubmit(submit)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.cellBackground, in: RoundedRectangle(cornerRadius: 8))
    }

    private func submit() {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        appModel.createItem(from: trimmed)
        text = ""
    }
}

/// The live interpretation preview under the input field.
struct ParsePreviewCard: View {
    let result: ParseResult

    private var draft: EventDraft { result.draft }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: draft.isTask ? "checkmark.circle" : "calendar")
                .foregroundStyle(Color.fantastical)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(draft.title.nilIfEmpty ?? (draft.isTask ? "New Task" : "New Event"))
                    .font(.akira(.callout))
                Text(scheduleDescription)
                    .font(.akira(.caption))
                    .foregroundStyle(.secondary)
                if !details.isEmpty {
                    Text(details)
                        .font(.akira(.caption))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color.cellBackground, in: RoundedRectangle(cornerRadius: 8))
    }

    private var scheduleDescription: String {
        guard let start = draft.startDate else { return "No date — press return to create" }
        let day = TimeFormatting.dayHeading(start)
        if draft.isAllDay {
            return "\(day) · all-day"
        }
        var text = "\(day) · \(TimeFormatting.timeString(start))"
        if !draft.isTask, let end = draft.endDate {
            text += " – \(TimeFormatting.timeString(end))"
        }
        return text
    }

    private var details: String {
        var parts: [String] = []
        if let location = draft.location { parts.append("📍 \(location)") }
        if !draft.attendeeNames.isEmpty { parts.append("👤 \(draft.attendeeNames.joined(separator: ", "))") }
        if let recurrence = draft.recurrence {
            let interval = recurrence.interval > 1 ? "\(recurrence.interval) " : ""
            let unit = recurrence.frequency.unitName + (recurrence.interval > 1 ? "s" : "")
            parts.append("↻ every \(interval)\(unit)")
        }
        if let alert = draft.alarmOffsetsMinutes.first { parts.append("⏰ \(alert)m before") }
        if let keyword = result.calendarKeyword { parts.append("/\(keyword)") }
        return parts.joined(separator: "   ")
    }
}
