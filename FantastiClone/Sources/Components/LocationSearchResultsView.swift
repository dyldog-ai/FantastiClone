import SwiftUI

/// Compact, keyboard-friendly suggestions beneath the event editor's location field.
struct LocationSearchResultsView: View {
    let results: [EventLocation]
    let select: (EventLocation) -> Void

    var body: some View {
        ForEach(results, id: \.self) { result in
            Button {
                select(result)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(result.name)
                        .foregroundStyle(.primary)
                    if let address = result.formattedAddress, address != result.name {
                        Text(address)
                            .font(.akira(.caption))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
