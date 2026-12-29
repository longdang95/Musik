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
                SearchPlaceholder(title: prompt, detail: String(localized: "Find songs, albums, artists, and playlists"))
            case .loading:
                LoadingView(String(localized: "Searching..."))
            case .loaded, .loadingMore:
                if self.viewModel.filteredItems.isEmpty {
                    SearchPlaceholder(title: String(localized: "No results found"), detail: String(localized: "Try searching for something else"))
                } else {
                    self.results(navigate: navigate)
                }
            case let .error(error):
                ErrorView(error: error) { self.viewModel.search() }
            }
        }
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
                    SearchLoadMore(viewModel: self.viewModel)
                }
            }
            .scrollTargetLayout()
            .padding(.vertical, self.skin == nil || songs.isEmpty ? 8 : 0)
        }
        .topFade(style: .themeOnly)
        .winampScrollBar()
        .keepsRowsInView { items.map(\.id) } playing: {
            items.filter { $0.song != nil && $0.song?.videoId == self.playerService.currentTrack?.videoId }.map(\.id)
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
