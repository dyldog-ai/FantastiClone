import EventKit

/// The portion of a repeating EventKit event to remove.
enum EventDeletionScope: Sendable, Equatable {
    case thisOccurrence
    case thisAndFutureOccurrences

    var eventKitSpan: EKSpan {
        switch self {
        case .thisOccurrence: .thisEvent
        case .thisAndFutureOccurrences: .futureEvents
        }
    }
}
