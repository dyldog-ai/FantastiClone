import Foundation

/// Saved event/task templates: reusable drafts that pre-fill the editor,
/// matching Fantastical's templates feature. Times are stored relative to
/// the day so instantiating a template lands it on the chosen date.
@MainActor
@Observable
final class TemplatesStore {
    struct Template: Identifiable, Codable, Hashable {
        var id: UUID = UUID()
        var name: String
        var draft: EventDraft
    }

    private let defaults: UserDefaults
    private static let key = "eventTemplates"

    private(set) var templates: [Template] = []

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode([Template].self, from: data) {
            templates = decoded
        }
    }

    func save(name: String, draft: EventDraft) {
        templates.append(Template(name: name, draft: draft))
        persist()
    }

    func remove(id: UUID) {
        templates.removeAll { $0.id == id }
        persist()
    }

    /// A draft from the template re-anchored onto `date`, keeping time of day and duration.
    func instantiate(_ template: Template, on date: Date, calendar: Calendar = .current) -> EventDraft {
        var draft = template.draft
        if let start = draft.startDate {
            let time = calendar.dateComponents([.hour, .minute], from: start)
            let newStart = calendar.date(
                bySettingHour: time.hour ?? 9, minute: time.minute ?? 0, second: 0, of: date
            ) ?? date
            let duration = draft.endDate?.timeIntervalSince(start) ?? 3600
            draft.startDate = newStart
            draft.endDate = newStart.addingTimeInterval(duration)
        } else {
            draft.startDate = date
        }
        return draft
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(templates) {
            defaults.set(data, forKey: Self.key)
        }
    }
}
