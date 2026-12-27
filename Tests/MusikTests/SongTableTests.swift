import SwiftUI
import Testing
@testable import Musik

@Suite("Song tables", .serialized, .tags(.service))
@MainActor
struct SongTableTests {
    @Test("A playlist is a table with a header, builds only the rows in view, and plays the song that is clicked")
    func playlist() async throws {
        let scene = try await Self.playlistScene(Self.songs(500, album: "Example album"))
        defer { scene.close() }

        #expect(await scene.settles { scene.element("Title, Artist, Album, Time") != nil })
        #expect(await scene.settles { scene.button(containing: "Example song 3,") != nil })
        #expect(scene.elements.count { $0.label.contains("Example song") } < 60)

        try scene.click(#require(scene.button(containing: "Example song 3,")))
        #expect(await eventually { scene.harness.player.currentTrack?.videoId == "song-3" })
        #expect(await scene.settles { scene.elements.contains { $0.label.contains("Now Playing") } })
    }

    @Test("Default keeps its own rows without a header")
    func stock() async throws {
        let scene = try await Self.playlistScene(Self.songs(5, album: "Example album"), isSkinned: false)
        defer { scene.close() }
        #expect(await scene.settles { scene.button(containing: "Example song 3,") != nil })
        #expect(!scene.elements.contains { $0.label.hasPrefix("Title") || $0.label.contains("Example album") })
    }

    @Test("An album leaves out the artist and album that every row would repeat, and an unavailable song can't be played")
    func album() async throws {
        let artist = TestFixtures.makeArtist(id: "UCalbum", name: "Example artist")
        let album = TestFixtures.makePlaylist(id: "MPREalbum", title: "Example album", author: artist)
        var songs = Self.songs(4, album: "Example album").map { $0.replacingDisplayMetadata(title: $0.title, artists: [artist], thumbnailURL: nil) }
        songs[1].isPlayable = false
        let scene = try await Self.playlistScene(songs, playlist: album)
        defer { scene.close() }

        #expect(await scene.settles { scene.element("Title, Time") != nil })
        try scene.click(#require(scene.button(containing: "Example song 2,")))
        try scene.click(#require(scene.button(containing: "Example song 4,")))
        #expect(await eventually { scene.harness.player.currentTrack != nil })
        #expect(scene.harness.player.currentTrack?.videoId == "song-4")
        #expect(scene.harness.player.queue.map(\.videoId) == ["song-1", "song-3", "song-4"])
    }

    @Test("Listening history is one table under its date titles, and a row plays its own day")
    func history() async throws {
        let songs = Self.songs(6)
        let days = [("Today", songs.prefix(2)), ("Yesterday", songs.dropFirst(2))].map { title, songs in
            HomeSection(id: title, title: title, items: songs.map(HomeSectionItem.song))
        }
        let skin = try await SkinFixture.bundled()
        let scene = PageScene(skin: skin) { harness, path in
            harness.client.sectionResponses[.history] = Page(items: days)
            return HistoryView(viewModel: HistoryViewModel(client: harness.client), path: path)
        }
        defer { scene.close() }

        #expect(await scene.settles { scene.element("Title, Artist, Time") != nil })
        let labels = scene.elements.map(\.label)
        #expect(labels.count { $0 == "Title, Artist, Time" } == 1)
        #expect(labels.contains("Today") && labels.contains("Yesterday"))
        try scene.click(#require(scene.button(containing: "Example song 4,")))
        #expect(await eventually { scene.harness.player.currentTrack?.videoId == "song-4" })
        #expect(scene.harness.player.queue.count == 4)
    }

    @Test("Search lists songs in a table in the order found, with albums, artists and playlists still in place")
    func search() async throws {
        let songs = Self.songs(2)
        let scene = try await Self.searchScene([
            .artist(TestFixtures.makeArtist(name: "Example band")), .song(songs[0]), .album(TestFixtures.makeAlbum(title: "Example record")),
            .video(songs[1]), .playlist(TestFixtures.makePlaylist(title: "Example mix")),
        ])
        defer { scene.close() }

        #expect(await scene.settles { scene.element("Title, Artist, Time") != nil })
        let names = ["Example band", "Example song 1", "Example record", "Example song 2", "Example mix"]
        let rows = names.compactMap { name in scene.button(containing: name) }
        #expect(rows.count == names.count)
        #expect(rows.map(\.frame.midY) == rows.map(\.frame.midY).sorted(by: >))
        #expect(rows.map(\.frame.height).allSatisfy { $0 == 22 })
        #expect(try #require(rows.first).label.contains("Artist"))
        try scene.click(#require(rows.last))
        #expect(await scene.settles { scene.path.value.count == 1 })
    }

    @Test("Search results without songs keep their artwork list")
    func searchWithoutSongs() async throws {
        let scene = try await Self.searchScene([.album(TestFixtures.makeAlbum(title: "Example record"))])
        defer { scene.close() }
        #expect(await scene.settles { scene.button(containing: "Example record") != nil })
        #expect(!scene.elements.contains { $0.label.hasPrefix("Title") })
    }

    @Test("Top songs of an artist are a numbered table with the albums they have")
    func topSongs() async throws {
        let skin = try await SkinFixture.bundled()
        let songs = Self.songs(500, album: "Example album")
        let destination = TopSongsDestination(artistId: "UC1", artistName: "Example artist", title: "Top songs", songs: songs, songsBrowseId: nil, songsParams: nil)
        let scene = PageScene(skin: skin) { harness, _ in
            TopSongsView(viewModel: PagedViewModel(topSongs: destination, client: harness.client))
        }
        defer { scene.close() }
        #expect(await scene.settles { scene.element("Title, Artist, Album, Time") != nil })
        #expect(await scene.settles { scene.button(containing: "Example song 2,") != nil })
        #expect(scene.elements.count { $0.label.contains("Example song") } < 60)
        try scene.click(#require(scene.button(containing: "Example song 2,")))
        #expect(await eventually { scene.harness.player.currentTrack?.videoId == "song-2" })
    }

    @Test("At the narrowest page, long titles leave the time and the like button in view, mirrored right to left", arguments: [LayoutDirection.leftToRight, .rightToLeft])
    func narrow(direction: LayoutDirection) async throws {
        let long = String(repeating: "Example song with a very long title ", count: 6)
        let songs = Self.songs(3, album: long).map { $0.replacingDisplayMetadata(title: long, artists: $0.artists, thumbnailURL: nil) }
        SongLikeStatusManager.shared.setStatus(.like, for: songs[0].videoId)
        defer { SongLikeStatusManager.shared.clearCache() }
        let scene = try await Self.playlistScene(songs, direction: direction)
        defer { scene.close() }
        #expect(await scene.settles { scene.button(containing: "Example artist 1,") != nil })
        let row = try #require(scene.button(containing: "Example artist 1,")).frame
        #expect(row.height == 22)
        #expect(row.minX >= 0 && row.maxX <= PageScene.narrowWidth)
        #expect(row.width >= PageScene.narrowWidth - 14)
    }

    @Test("Columns fill the row, and flexible ones share what the number and time leave", arguments: [320, 506, 1200])
    func widths(total: CGFloat) {
        let columns = SongTableColumns(Self.songs(1200, album: "Example album"))
        let widths = columns.widths(in: total)
        #expect(widths.reduce(0, +) == total)
        #expect(widths.allSatisfy { $0 > 40 })
        #expect(widths[1] > widths[2])
        #expect(abs(widths[2] - widths[3]) <= 1)
    }

    @Test("Columns without data are left out")
    func columns() {
        #expect(SongTableColumns(Self.songs(2)).columns == [.number, .title, .artist, .time])
        #expect(SongTableColumns([TestFixtures.makeSong(duration: nil)]).columns == [.number, .title, .artist])
        #expect(SongTableColumns([]).columns == [.number, .title])
        let author = TestFixtures.makeArtist(id: "UCalbum", name: "Example band")
        let album = TestFixtures.makePlaylist(id: "MPREalbum", author: author)
        #expect(SongTableColumns(PlaylistDetail(playlist: album, tracks: Self.songs(2, album: "Example album"))).columns == [.number, .title, .artist, .time])
    }

    static func songs(_ count: Int, album: String? = nil) -> [Song] {
        (1 ... count).map { index in
            Song(
                id: "song-\(index)", title: "Example song \(index)", artists: [Artist(id: "UC\(index)", name: "Example artist \(index)")],
                album: album.map { TestFixtures.makeAlbum(id: "MPRE\(index)", title: $0) }, duration: 200, videoId: "song-\(index)"
            )
        }
    }

    private static func searchScene(_ items: [SearchResultItem]) async throws -> PageScene {
        let skin = try await SkinFixture.bundled()
        var model: SearchViewModel?
        let scene = PageScene(skin: skin) { harness, path in
            harness.client.searchResponse = SearchResponse(items: items)
            let search = SearchViewModel(client: harness.client)
            model = search
            search.query = "example"
            return SearchView(viewModel: search, path: path, focusTrigger: .constant(false))
        }
        let search = try #require(model)
        try #require(await scene.settles {
            if search.loadingState == .idle {
                search.searchImmediately()
            }
            return search.loadingState == .loaded
        })
        return scene
    }

    private static func playlistScene(
        _ songs: [Song], playlist: Playlist = TestFixtures.makePlaylist(), isSkinned: Bool = true, direction: LayoutDirection = .leftToRight
    ) async throws -> PageScene {
        let skin = isSkinned ? try await SkinFixture.bundled() : nil
        return PageScene(skin: skin, direction: direction) { harness, _ in
            harness.client.playlistDetails[playlist.id] = PlaylistDetail(playlist: playlist, tracks: songs)
            return PlaylistDetailScreen(playlist: playlist, viewModel: PlaylistDetailViewModel(playlist: playlist, client: harness.client))
        }
    }
}
