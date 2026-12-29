import SwiftUI

struct ExplicitBadge: View {
    @Environment(\.textMetrics) private var metrics

    var body: some View {
        Text(String(localized: "E"))
            .font(self.metrics.font(8, weight: .semibold))
            .foregroundStyle(.background)
            .frame(width: self.metrics.scaled(12), height: self.metrics.scaled(12))
            .background(.secondary, in: .rect(cornerRadius: 2.5))
            .accessibilityLabel(Text(String(localized: "Explicit")))
    }
}
