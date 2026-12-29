import SwiftUI

struct SearchPlaceholder: View {
    let title: String
    let detail: String
    @Environment(\.textMetrics) private var metrics

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 48))
                .foregroundStyle(.artworkTertiary)
            Text(self.title)
                .font(self.metrics.font(.title3))
                .foregroundStyle(.artworkSecondary)
            Text(self.detail)
                .font(self.metrics.font(.subheadline))
                .foregroundStyle(.artworkTertiary)
        }
        .multilineTextAlignment(self.metrics.isStandard ? .leading : .center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct SearchLoadMore: View {
    let viewModel: SearchViewModel
    @Environment(\.winampSkin) private var skin
    @Environment(\.textMetrics) private var metrics

    var body: some View {
        if self.viewModel.loadingState == .loadingMore {
            HStack {
                ProgressView().controlSize(.small)
                Text("Loading more...", comment: "Shown while loading more search results")
                    .font(self.metrics.font(.subheadline))
                    .foregroundStyle(.artworkSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
        } else {
            Button {
                Task { await self.viewModel.loadMore() }
            } label: {
                Text("Load More", comment: "Button to load more search results")
                    .frame(maxWidth: self.skin == nil ? .infinity : nil)
                    .padding(.vertical, self.skin == nil ? 16 : 0)
            }
            .winampButton(else: .plain)
            .font(self.metrics.font(.subheadline))
            .foregroundStyle(.artworkSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, self.skin == nil ? 0 : 8)
            .task { await self.viewModel.loadMore() }
        }
    }
}
