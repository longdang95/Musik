import SwiftUI

struct QueueView: View {
    @Environment(PlayerService.self) private var playerService
    @Environment(\.textMetrics) private var metrics

    var body: some View {
        CompatGlassContainer(spacing: 0) {
            VStack(spacing: 0) {
                self.header
                Divider().opacity(0.3)
                QueueList(isEditable: false)
            }
            .frame(width: self.metrics.panelWidth(280))
            .compatGlass(interactive: true, in: .rect(cornerRadius: 20))
        }
        .compatGlassTransition(.materialize)
        .accessibilityIdentifier(AccessibilityID.Queue.container)
    }

    private var header: some View {
        HStack {
            Text(String(localized: "Up Next"))
                .font(self.metrics.font(.headline))
            Spacer()
            if self.playerService.queue.count > 1 {
                Button(String(localized: "Clear")) { self.playerService.clearQueue() }
                    .font(self.metrics.font(.subheadline))
                    .foregroundStyle(.red)
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(AccessibilityID.Queue.clearButton)
            }
            Button {
                self.playerService.presentation.toggleQueueDisplayMode()
            } label: {
                Label(String(localized: "Edit"), systemImage: "square.and.pencil")
                    .font(self.metrics.font(12))
                    .foregroundStyle(.artworkSecondary)
            }
            .buttonStyle(.plain)
            .help(String(localized: "Open queue in side panel"))
            .accessibilityLabel(String(localized: "Open queue in side panel"))
        }
        .fitsHeader(self.metrics)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

#Preview("Queue View") {
    QueueView()
        .environment(PlayerService())
        .environment(FavoritesManager.shared)
        .frame(height: 600)
}
