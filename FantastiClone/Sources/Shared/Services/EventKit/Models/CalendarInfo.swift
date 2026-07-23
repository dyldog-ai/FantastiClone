import Foundation
import SwiftUI

/// A snapshot of an event calendar or reminder list.
struct CalendarInfo: Identifiable, Hashable {
    enum Kind: Hashable {
        case events
        case reminders
    }

    let id: String
    let kind: Kind
    let title: String
    let color: Color
    let sourceName: String
    let allowsModifications: Bool
    let isSubscribed: Bool
}
