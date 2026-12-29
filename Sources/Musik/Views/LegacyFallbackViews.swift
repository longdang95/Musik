import SwiftUI

struct SimplePlaylistDetailView: View {
    let playlist: Playlist
    @State private var viewModel: PlaylistDetailViewModel
    @Environment(PlayerService.self) private var playerService
    @Environment(AuthService.self) private var authService
    @Environment(\.winampSkin) private var skin
    @Environment(\.pageMetrics) private var metrics

    init(playlist: Playlist, viewModel: PlaylistDetailViewModel) {
        self.playlist = playlist
        self._viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        Group {
            switch self.viewModel.loadingState {
            case .idle, .loading:
                LoadingView(String(localized: "Loading playlist..."))
            case .loaded, .loadingMore:
                if let detail = viewModel.playlistDetail {
                    self.content(detail)
                } else {
                    ErrorView(title: String(localized: "Unable to load playlist"), message: String(localized: "Playlist not found")) {
                        Task { await self.viewModel.load() }
                    }
                }
            case let .error(error):
                ErrorView(error: error) { Task { await self.viewModel.load() } }
            }
        }
        .topFade(style: .themeOnly)
        .deepColorPage(artwork: [self.viewModel.playlistDetail?.thumbnailURL, self.playlist.thumbnailURL].map { $0?.highQualityThumbnailURL })
        .pageTitle(self.playlist.title, summary: self.viewModel.playlistDetail?.lengthSummary)
        .playerBarSafeArea {
            if !self.viewModel.loadingState.isError {
                PlayerBar()
                    .environment(\.playerBarCurrentAlbumIDs, PlayerBarCurrentRoute.albumIDs(for: self.playlist, detail: self.viewModel.playlistDetail))
            }
        }
        .task(id: self.viewModel.loadingState == .idle) {
            guard self.viewModel.loadingState == .idle else { return }
            await self.viewModel.ensureLoaded()
        }
        .refreshable { await self.viewModel.refresh() }
    }

    private func content(_ detail: PlaylistDetail) -> some View {
        ScrollView {
            Group {
                if self.skin == nil {
                    VStack(alignment: .leading, spacing: 16) {
                        self.header(detail)
                        VStack(spacing: 0) {
                            ForEach(Array(detail.tracks.enumerated()), id: \.offset) { index, track in
                                self.row(track, index: index, in: detail.tracks)
                                Divider().opacity(0.2)
                            }
                            self.loadingMore
                        }
                        .scrollTargetLayout()
                    }
                    .padding([.horizontal, .top], 20)
                    .padding(.bottom, 100)
                } else {
                    self.table(detail)
                }
            }
            .deepColorText()
        }
        .winampScrollBar()
        .keepsRowsInView { Array(detail.tracks.indices) } playing: { detail.tracks.playingIndices(in: self.playerService) }
    }

    private func table(_ detail: PlaylistDetail) -> some View {
        LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
            self.header(detail).padding(12)
            SongTable(SongTableColumns(detail)) {
                ForEach(Array(detail.tracks.enumerated()), id: \.offset) { index, track in
                    self.row(track, index: index, in: detail.tracks)
                }
            }
            self.loadingMore.frame(maxWidth: .infinity)
        }
        .scrollTargetLayout()
        .padding(.bottom, 12)
    }

    @ViewBuilder
    private var loadingMore: some View {
        if self.viewModel.loadingState == .loadingMore {
            ProgressView().controlSize(.small).padding()
        }
    }

    private func header(_ detail: PlaylistDetail) -> some View {
        let playable = detail.tracks.filter(\.isPlayable)
        return HStack(alignment: .top, spacing: 20) {
            Self.artwork(detail.thumbnailURL, size: self.metrics.playlist.simpleArtwork, radius: 8)
            VStack(alignment: .leading, spacing: 8) {
                Text(detail.title).font(.largeTitle.bold())
                if let author = detail.author?.name {
                    Text(author).foregroundStyle(.artworkSecondary)
                }
                Text(detail.trackCountDisplay).font(.subheadline).foregroundStyle(.artworkSecondary)
                HStack(spacing: 10) {
                    Button(String(localized: "Play"), systemImage: "play.fill") {
                        Task { await self.playerService.playQueue(playable, startingAt: 0) }
                    }
                    .winampButton(else: .borderedProminent)
                    Button(String(localized: "Shuffle"), systemImage: "shuffle") {
                        if !self.playerService.shuffleEnabled {
                            self.playerService.toggleShuffle()
                        }
                        Task { await self.playerService.playQueue(playable, startingAt: 0) }
                    }
                    .winampButton(else: .bordered)
                }
                .disabled(playable.isEmpty)
                .padding(.top, 6)
            }
            Spacer()
        }
    }

    private func row(_ track: Song, index: Int, in tracks: [Song]) -> some View {
        HoverObservingRow { isHovered in
            let like = LikeButton(song: track, isRowHovered: isHovered, allowsActions: self.authService.hasPersonalAccount)
            let artist = self.viewModel.playlistDetail?.artistNames(of: track).joined(separator: ", ")
            Button {
                self.play(index, in: tracks)
            } label: {
                SongTableLabel(song: track, number: index + 1, like: like, artist: artist) {
                    SimplePlaylistRowLabel(track: track, index: index).opacity(track.isPlayable ? 1 : 0.5)
                }
            }
            .buttonStyle(.plain)
            .disabled(!track.isPlayable)
            .songTableHighlight(isShown: isHovered && track.isPlayable)
        }
        .contextMenu {
            if track.isPlayable {
                SongContextMenu(
                    song: track,
                    client: self.viewModel.client,
                    play: { self.play(index, in: tracks) },
                    showsGoToAlbum: self.viewModel.playlistDetail?.isAlbum != true
                )
            }
        }
        .onAppear { self.viewModel.loadMoreIfNeeded(appearingAt: index, of: tracks.count) }
    }

    private func play(_ index: Int, in tracks: [Song]) {
        guard tracks.indices.contains(index), tracks[index].isPlayable else { return }
        let start = tracks[...index].filter(\.isPlayable).count - 1
        Task { await self.playerService.playQueue(tracks.filter(\.isPlayable), startingAt: start) }
    }

    fileprivate static func artwork(_ url: URL?, size: CGFloat, radius: CGFloat) -> some View {
        AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { Color.secondary.opacity(0.2) }
            .frame(width: size, height: size)
            .artworkShape(cornerRadius: radius)
    }
}

private struct SimplePlaylistRowLabel: View {
    let track: Song
    let index: Int
    @Environment(\.textMetrics) private var metrics

    var body: some View {
        HStack(spacing: 12) {
            Text("\(self.index + 1)")
                .font(self.metrics.font(.callout).monospacedDigit())
                .foregroundStyle(.artworkSecondary)
                .numberColumn(28, self.metrics)
            SimplePlaylistDetailView.artwork(self.track.thumbnailURL, size: self.metrics.scaled(36), radius: 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(self.track.title).lineLimit(1)
                Text(self.track.artistsDisplay).font(self.metrics.font(.caption)).foregroundStyle(.artworkSecondary).lineLimit(1)
            }
            Spacer()
            if self.track.duration != nil {
                Text(self.track.durationDisplay).font(self.metrics.font(.caption).monospacedDigit()).foregroundStyle(.artworkSecondary)
            }
        }
        .font(self.metrics.font(.body))
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
    }
}

private extension LoadingState {
    var isError: Bool {
        if case .error = self {
            true
        } else {
            false
        }
    }
}

struct SimpleLyricsView: View {
    @Environment(PlayerService.self) private var playerService
    @Environment(SyncedLyricsService.self) private var syncedLyricsService
    @Environment(\.textMetrics) private var metrics

    let client: any YTMusicClientProtocol
    var showsHeader = true
    var preferredWidth: CGFloat? = 280
    var showsPanel = true

    var body: some View {
        CompatGlassContainer(spacing: 0) {
            VStack(spacing: 0) {
                if self.showsHeader {
                    Text(String(localized: "Lyrics")).font(self.metrics.font(.headline)).frame(maxWidth: .infinity, alignment: .leading).padding()
                    Divider().opacity(0.3)
                }
                self.content.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(width: self.preferredWidth.map(self.metrics.panelWidth))
            .compatGlass(interactive: true, in: .rect(cornerRadius: 20), isEnabled: self.showsPanel)
        }
        .looksUpLyrics(client: self.client)
        .followsLyrics()
        .accessibilityIdentifier(AccessibilityID.Lyrics.fallbackPanel)
    }

    @ViewBuilder
    private var content: some View {
        if self.playerService.currentTrack == nil {
            self.message("play.circle", String(localized: "No Song Playing"), String(localized: "Play a song to view its lyrics here."))
        } else if self.syncedLyricsService.isLoading(for: self.playerService.currentTrack) {
            VStack(spacing: 16) {
                ProgressView().frame(width: 20, height: 20)
                Text(String(localized: "Loading lyrics...")).font(self.metrics.font(.subheadline)).foregroundStyle(.artworkSecondary)
            }
        } else {
            switch self.syncedLyricsService.currentLyrics {
            case let .synced(synced):
                SyncedLyricsDisplayView(
                    lyrics: synced,
                    currentLineIndex: self.playerService.currentLyricsLineIndex,
                    displayTimeMs: self.playerService.currentLyricsDisplayTimeMs
                ) { timeMs in
                    Task { await self.playerService.seek(to: Double(timeMs) / 1000.0) }
                }
            case let .plain(plain):
                self.plainLyrics(plain)
            case .unavailable:
                self.message("music.note", String(localized: "No Lyrics Available"), String(localized: "There aren't any lyrics available for this song."))
            }
        }
    }

    private func plainLyrics(_ lyrics: Lyrics) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(lyrics.text).font(self.metrics.font(15, weight: .medium)).lineSpacing(8).textSelection(.enabled).padding(.vertical, 20)
                if let source = lyrics.source {
                    Divider()
                    Text(source).font(self.metrics.font(.caption)).foregroundStyle(.artworkTertiary).padding(.vertical, 12)
                }
            }
            .padding(.horizontal, 16)
        }
        .keepsRelativePosition()
    }

    private func message(_ icon: String, _ title: String, _ detail: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 40)).foregroundStyle(.artworkTertiary)
            Text(title).font(self.metrics.font(.headline)).foregroundStyle(.artworkSecondary)
            Text(detail).font(self.metrics.font(.subheadline)).foregroundStyle(.artworkTertiary).multilineTextAlignment(.center).padding(.horizontal, 24)
        }
    }
}
