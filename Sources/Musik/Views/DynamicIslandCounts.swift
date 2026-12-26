import SwiftUI

struct DynamicIslandCounts: View {
    let counts: SongCounts

    var body: some View {
        HStack(spacing: 10) {
            self.item(self.counts.views, symbol: "eye", label: String(localized: "Views"))
            self.item(self.counts.likes, symbol: "hand.thumbsup", label: String(localized: "Likes"))
            self.item(self.counts.comments, symbol: "text.bubble", label: String(localized: "Comments"))
        }
        .monospacedDigit()
        .fixedSize()
    }

    @ViewBuilder
    private func item(_ value: String?, symbol: String, label: String) -> some View {
        if let value {
            HStack(spacing: 3) {
                Image(systemName: symbol).accessibilityHidden(true)
                Text(verbatim: value).accessibilityLabel(Text(verbatim: "\(label): \(value)"))
            }
        }
    }
}
