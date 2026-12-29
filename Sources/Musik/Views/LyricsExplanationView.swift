import SwiftUI

@available(macOS 26.0, *)
struct LyricsExplanationView: View {
    let state: LyricsExplainer.State
    let onRetry: () -> Void
    @Environment(\.textMetrics) private var metrics

    var body: some View {
        switch self.state {
        case .idle, .explaining(nil), .explained(_, isShown: false):
            EmptyView()
        case let .explaining(partial?):
            self.section(mood: partial.mood, themes: partial.themes ?? [], explanation: partial.explanation)
        case let .explained(summary, _):
            self.section(mood: summary.mood, themes: summary.themes, explanation: summary.explanation)
        case let .failed(message):
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Text(message)
                    .font(self.metrics.font(.subheadline))
                    .foregroundStyle(.artworkSecondary)
                Spacer()
                Button(String(localized: "Retry"), action: self.onRetry)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
            .padding(16)
            .background(.orange.opacity(0.05))
        }
    }

    private var spinner: some View {
        ProgressView()
            .controlSize(.small)
            .scaleEffect(0.6)
            .frame(width: 10, height: 10)
    }

    private func section(mood: String?, themes: [String], explanation: String?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "heart.circle.fill")
                    .foregroundStyle(.skin(\.accent, else: .pink))
                if let mood {
                    Text(mood.capitalized)
                        .font(self.metrics.font(.subheadline).weight(.medium))
                } else {
                    self.spinner
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)

            if !themes.isEmpty {
                self.themesRow(themes)
            }

            self.explanationRow(explanation)
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
        }
        .background(.skin(\.surface, opacity: 0.4, else: .purple.opacity(0.05)))
    }

    private func themesRow(_ themes: [String]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(themes, id: \.self) { theme in
                    Text(theme)
                        .font(self.metrics.font(.caption))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(.skinSurface(else: .purple.opacity(0.2)))
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 16)
        }
    }

    @ViewBuilder
    private func explanationRow(_ explanation: String?) -> some View {
        if let explanation {
            Text(explanation)
                .font(self.metrics.font(.subheadline))
                .foregroundStyle(.artworkSecondary)
        } else {
            HStack(spacing: 8) {
                self.spinner
                Text(String(localized: "Analyzing..."))
                    .font(self.metrics.font(.subheadline))
                    .foregroundStyle(.artworkTertiary)
            }
        }
    }
}
