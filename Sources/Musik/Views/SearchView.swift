import SwiftUI

struct SearchView: View {
    @State private var viewModel: SearchViewModel
    @Binding var focusTrigger: Bool
    @Binding private var path: NavigationPath
    @Environment(PlayerService.self) private var playerService
    @Environment(\.winampSkin) private var skin
    @FocusState private var isSearchFieldFocused: Bool
    @State private var networkMonitor = NetworkMonitor.shared

    init(viewModel: SearchViewModel, path: Binding<NavigationPath>, focusTrigger: Binding<Bool>) {
        self._path = path
        self._viewModel = State(initialValue: viewModel)
        self._focusTrigger = focusTrigger
    }

    var body: some View {
        MusicRootStack(item: .search, title: "Search", client: self.viewModel.client, navigationPath: self.$path) { navigate in
            VStack(spacing: 0) {
                SearchBar(viewModel: self.viewModel, isFocused: self.$isSearchFieldFocused)
                    .zIndex(1)
                ArtworkDivider()
                self.content(navigate: navigate).textSize(\.searchResults)
            }
        }
        .onAppear { self.isSearchFieldFocused = self.skin == nil }
        .onChange(of: self.focusTrigger) { _, newValue in
            if newValue, self.skin == nil {
                self.isSearchFieldFocused = true
                self.focusTrigger = false
            }
        }
    }

    @ViewBuilder
    private func content(navigate: @escaping ContextMenuNavigate) -> some View {
        if !self.networkMonitor.isConnected {
            ErrorView.offline { self.viewModel.search() }
        } else {
            switch self.viewModel.loadingState {
            case .idle:
                let prompt = self.viewModel.query.isEmpty ? String(localized: "Search for your favorite music") : String(localized: "Press Enter to search")
                Self.placeholder(prompt, detail: String(localized: "Find songs, albums, artists, and playlists"))
            case .loading:
                LoadingView(String(localized: "Searching..."))
            case .loaded, .loadingMore:
                if self.viewModel.filteredItems.isEmpty {
                    Self.placeholder(String(localized: "No results found"), detail: String(localized: "Try searching for something else"))
                } else {
                    self.results(navigate: navigate)
                }
            case let .error(error):
                ErrorView(error: error) { self.viewModel.search() }
            }
        }
    }

    private static func placeholder(_ title: String, detail: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 48))
                .foregroundStyle(.artworkTertiary)
            Text(title)
                .font(.title3)
                .foregroundStyle(.artworkSecondary)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.artworkTertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func results(navigate: @escaping ContextMenuNavigate) -> some View {
        let items = self.viewModel.filteredItems
        let songs = items.compactMap(\.song)
        return ScrollView {
            LazyVStack(spacing: 0, pinnedViews: .sectionHeaders) {
                if songs.isEmpty {
                    self.rows(items, navigate: navigate)
                } else {
                    SongTable(SongTableColumns(songs, rowCount: items.count)) { self.rows(items, navigate: navigate) }
                }
                if self.viewModel.hasMoreResults {
                    self.loadMore
                }
            }
            .scrollTargetLayout()
            .padding(.vertical, self.skin == nil || songs.isEmpty ? 8 : 0)
        }
        .topFade(style: .themeOnly)
        .winampScrollBar()
        .keepsRowsInView { items.map(\.id) } playing: {
            items.first { $0.song?.videoId == self.playerService.currentTrack?.videoId && $0.song != nil }?.id
        }
    }

    private func rows(_ items: [SearchResultItem], navigate: @escaping ContextMenuNavigate) -> some View {
        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
            SearchResultRow(item: item, index: index, client: self.viewModel.client, navigate: navigate) {
                self.open(item, navigate: navigate)
            }
            SongRowDivider(inset: 24, content: 48)
        }
    }

    @ViewBuilder
    private var loadMore: some View {
        if self.viewModel.loadingState == .loadingMore {
            HStack {
                ProgressView().controlSize(.small)
                Text("Loading more...", comment: "Shown while loading more search results")
                    .font(.subheadline)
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
            .font(.subheadline)
            .foregroundStyle(.artworkSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, self.skin == nil ? 0 : 8)
            .task { await self.viewModel.loadMore() }
        }
    }

    private func open(_ item: SearchResultItem, navigate: ContextMenuNavigate) {
        switch item {
        case let .song(song), let .video(song):
            Task { await self.playerService.playWithRadio(song: song) }
        case let .artist(artist), let .profile(artist):
            navigate(artist)
        case let .album(album), let .audiobook(album):
            navigate(album.detailPlaylist())
        case let .playlist(playlist):
            navigate(playlist)
        case let .podcastShow(show):
            navigate(show)
        case let .podcastEpisode(episode):
            Task { await self.playerService.play(song: episode.playbackSong) }
        }
    }
}
