import SwiftUI

struct HistoryView: View {
    @State private var viewModel: HistoryViewModel
    @Binding private var path: NavigationPath
    @Environment(PlayerService.self) private var playerService
    @Environment(\.winampSkin) private var skin
    @Environment(\.pageMetrics) private var metrics

    init(viewModel: HistoryViewModel, path: Binding<NavigationPath>) {
        self._path = path
        self._viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        MusicRootStack(item: .history, title: "Listening History", client: self.viewModel.client, navigationPath: self.$path) { _ in
            FeedStateView(state: self.viewModel.loadingState, retry: self.refresh) {
                LoadingView()
            } content: {
                self.content
            }
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    self.refreshButton
                }
            }
        }
        .textSize(\.songLists)
        .task {
            if self.viewModel.loadingState == .idle {
                await self.viewModel.load()
                self.viewModel.syncObservedPlayback(videoId: self.playerService.currentTrack?.videoId)
            }
        }
        .onAppear {
            self.viewModel.schedulePlaybackRefreshIfNeeded(for: self.playerService.currentTrack?.videoId)
        }
        .onChange(of: self.playerService.currentTrack?.videoId) { _, videoId in
            self.viewModel.schedulePlaybackRefreshIfNeeded(for: videoId)
        }
        .refreshable {
            await self.viewModel.refresh()
        }
    }

    private func refresh() {
        Task { await self.viewModel.refresh() }
    }

    private var refreshButton: some View {
        let isRefreshing = self.viewModel.isRefreshingHistory
        return Button(action: self.refresh) {
            Image(systemName: "arrow.clockwise")
                .rotationEffect(.degrees(isRefreshing ? 360 : 0))
                .animation(isRefreshing ? .linear(duration: 0.8).repeatForever(autoreverses: false) : .default, value: isRefreshing)
        }
        .help(String(localized: "Refresh"))
        .disabled(isRefreshing)
    }

    private var header: some View {
        HStack(spacing: 16) {
            RoundedRectangle(cornerRadius: self.metrics.history.iconRadius)
                .fill(.skin(\.accent, else: LinearGradient(colors: [.blue, .purple], startPoint: .topLeading, endPoint: .bottomTrailing)))
                .frame(width: 80, height: 80)
                .overlay {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 32))
                        .foregroundStyle(.skin(\.onAccent, else: .white))
                }
            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "History"))
                    .font(.title2)
                    .fontWeight(.bold)
                let todayCount = self.viewModel.items.first?.items.count ?? 0
                Text(String(localized: "\(todayCount) songs listened today"))
                    .font(.subheadline)
                    .foregroundStyle(.artworkSecondary)
            }
            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
    }

    private var content: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                self.header
                SongTable(SongTableColumns(self.viewModel.items.flatMap(\.songs))) {
                    ForEach(self.viewModel.items, content: self.section)
                }
                if self.viewModel.hasMore || self.viewModel.loadingState == .loadingMore {
                    LoadMoreFooter(
                        isLoading: self.viewModel.loadingState == .loadingMore || self.viewModel.isRefreshingHistory,
                        title: "Load More History",
                        loadingTitle: "Loading more history...",
                        autoLoad: true,
                        autoLoadTrigger: self.viewModel.items.count
                    ) {
                        await self.viewModel.loadMore()
                    }
                }
            }
            .scrollTargetLayout()
            .padding(.vertical, 20)
        }
        .topFade(style: .themeOnly)
        .winampScrollBar()
        .keepsRowsInView { self.viewModel.items.flatMap(\.rowIDs) } playing: { self.playingRow }
        .accessibilityIdentifier(AccessibilityID.History.scrollView)
    }

    @ViewBuilder
    private func section(_ section: HomeSection) -> some View {
        HistoryDateHeader(title: section.title)
        let songs = section.songs
        ForEach(Array(songs.enumerated()), id: \.offset) { index, song in
            self.row(song, queue: songs, index: index)
                .id(section.rowID(index))
            if index < songs.count - 1 {
                SongRowDivider(inset: 24, content: 48)
            }
        }
    }

    private var playingRow: String? {
        self.viewModel.items.lazy
            .compactMap { section in section.songs.playingIndex(in: self.playerService).map(section.rowID) }
            .first
    }

    private func row(_ song: Song, queue: [Song], index: Int) -> some View {
        HoverObservingRow { isHovered in
            let like = LikeButton(song: song, isRowHovered: isHovered)
            Button {
                self.play(queue, at: index)
            } label: {
                SongTableLabel(song: song, number: index + 1, like: like) { HistoryRowLabel(song: song, like: like) }
            }
            .buttonStyle(.plain)
            .songTableHighlight(isShown: isHovered)
        }
        .contextMenu {
            SongContextMenu(song: song, client: self.viewModel.client, play: { self.play(queue, at: index) })
        }
    }

    private func play(_ queue: [Song], at index: Int) {
        Task { await self.playerService.playQueue(queue, startingAt: index) }
    }
}

private struct HistoryDateHeader: View {
    let title: String
    @Environment(\.winampSkin) private var skin
    @Environment(\.pageMetrics) private var page
    @Environment(\.textMetrics) private var metrics

    var body: some View {
        Text(self.title)
            .font(self.skin == nil ? self.metrics.font(.title3) : self.metrics.font(12))
            .fontWeight(.semibold)
            .padding(.horizontal, self.page.history.inset)
            .padding(.top, self.page.history.top)
            .padding(.bottom, self.page.history.bottom)
            .accessibilityAddTraits(self.skin == nil ? [] : .isHeader)
    }
}

private struct HistoryRowLabel: View {
    let song: Song
    let like: LikeButton
    @Environment(\.textMetrics) private var metrics

    var body: some View {
        HStack(spacing: 12) {
            SongThumbnailView(song: self.song, size: self.metrics.scaled(48))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(self.song.title).font(self.metrics.font(14)).lineLimit(1)
                    if self.song.isExplicit {
                        ExplicitBadge()
                    }
                }
                Text(self.song.artistsDisplay).foregroundStyle(.artworkSecondary).lineLimit(1)
            }
            Spacer()
            Text(self.song.durationDisplay).foregroundStyle(.artworkSecondary)
            self.like
            Image(systemName: "play.circle")
                .font(self.metrics.font(.title2))
                .foregroundStyle(.artworkSecondary)
        }
        .font(self.metrics.font(12))
        .padding(.horizontal, 24)
        .padding(.vertical, 8)
    }
}

private extension HomeSection {
    var rowIDs: [String] {
        self.songs.indices.map(self.rowID)
    }

    func rowID(_ index: Int) -> String {
        "\(self.id)-\(index)"
    }

    var songs: [Song] {
        self.items.compactMap { item in
            if case let .song(song) = item {
                song
            } else {
                nil
            }
        }
    }
}
