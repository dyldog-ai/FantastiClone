import SwiftUI

/// Fantastical's classic view: NLP input bar, horizontal DayTicker strip,
/// and an agenda list grouped by day.
struct DayTickerListView: View {
    @Environment(AppModel.self) private var appModel

    var body: some View {
        VStack(spacing: 0) {
            ParseInputBar()
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            DayTickerStrip()
            Divider()
            AgendaListView()
        }
    }
}
