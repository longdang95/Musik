import SwiftUI

struct ArtistTopSongsSection: View {
    let detail: ArtistDetail
    let viewModel: ArtistDetailViewModel
    let visible: VisibleRows<String>
    @Environment(PlayerService.self) private var playerService

    private var title: String {
        self.detail.songsSectionTitle ?? String(localized: "Top songs")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            self.header
            let songs = self.viewModel.displayedSongs
            VStack(spacing: 0) {
                SongTable(SongTableColumns(songs)) {
                    ForEach(Array(songs.enumerated()), id: \.offset) { index, song in
                        SongListRow(song: song, number: index + 1, density: .compact, client: self.viewModel.client) {
                            self.play(song, displayedIndex: index, displayed: songs)
                        }
                        .id(Self.rowID(index))
                        .reportsVisibility(of: Self.rowID(index), to: self.visible)
                        if index < songs.count - 1 {
                            SongRowDivider(inset: 4, content: 40)
                        }
                    }
                }
            }
        }
    }

    nonisolated static func rowID(_ index: Int) -> String {
        "song-\(index)"
    }

    private var header: some View {
        HStack {
            Text(self.title)
                .font(.title2)
                .fontWeight(.bold)
            Spacer()
            if self.viewModel.hasMoreSongs {
                NavigationLink(value: TopSongsDestination(
                    artistId: self.detail.id,
                    artistName: self.detail.name,
                    title: self.title,
                    songs: self.detail.songs,
                    songsBrowseId: self.detail.songsBrowseId,
                    songsParams: self.detail.songsParams
                )) {
                    Text(String(localized: "See all"))
                }
                .winampButton(else: .plain)
                .font(.subheadline)
                .foregroundStyle(.artworkSystemAccent)
            }
        }
    }

    private func play(_ song: Song, displayedIndex: Int, displayed: [Song]) {
        let intent = self.playerService.beginMusicPlaybackIntent()
        let preceding = displayed.prefix(displayedIndex)
        let exactOrdinal = preceding.count { $0.id == song.id && $0.videoId == song.videoId }
        let videoOrdinal = preceding.count { $0.videoId == song.videoId }
        Task {
            let all = await self.viewModel.getAllSongs()
            guard self.playerService.acceptsMusicPlaybackIntent(intent) else { return }
            let exact = all.indices.filter { all[$0].id == song.id && all[$0].videoId == song.videoId }
            let byVideo = all.indices.filter { all[$0].videoId == song.videoId }
            let start = exact[safe: exactOrdinal] ?? byVideo[safe: videoOrdinal] ?? (all.indices.contains(displayedIndex) ? displayedIndex : 0)
            await self.playerService.playQueue(all, startingAt: start, deferringSmartShuffleFill: false, intent: intent)
        }
    }
}
