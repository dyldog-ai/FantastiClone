import SwiftUI
import WidgetKit

/// The bundle of home screen and lock screen widgets for FantastiClone.
@main
struct FantastiCloneWidgetBundle: WidgetBundle {
    var body: some Widget {
        UpNextWidget()
        AgendaWidget()
        MonthWidget()
        TasksWidget()
        ConferenceCallWidget()
        #if os(iOS)
        AccessoryUpNextWidget()
        #endif
    }
}
