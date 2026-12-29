import SwiftUI
import Testing
@testable import Musik

@Suite("Page text size", .serialized, .tags(.service))
@MainActor
struct PageTextSizeTests {
    enum Page: String, CaseIterable, Sendable {
        case playlist, album, history, topSongs, artist, search

        static let long = [playlist, history, topSongs, search]
    }

    @Test("Rows and headers of a song table grow with their own area, while the page is open", arguments: Page.allCases)
    func table(page: Page) async throws {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        let scene = try await Self.scene(page)
        defer { scene.close() }
        #expect(await scene.settles { Self.row(1, in: scene)?.frame.height == 22 })
        #expect(Self.header(in: scene)?.frame.height == 18)

        SettingsManager.shared.textSizes = page == .search ? TextSizes(songLists: .largest) : TextSizes(searchResults: .largest)
        #expect(await !eventually(timeout: .milliseconds(200)) { Self.row(1, in: scene)?.frame.height != 22 })
        SettingsManager.shared.textSizes = page == .search ? TextSizes(searchResults: .largest) : TextSizes(songLists: .largest)
        #expect(await scene.settles { Self.row(1, in: scene)?.frame.height == 33 })
        #expect(await scene.settles { Self.header(in: scene)?.frame.height == 27 })
        SettingsManager.shared.textSizes = TextSizes()
        #expect(await scene.settles { Self.row(1, in: scene)?.frame.height == 22 })
    }

    @Test("Rows of the standard look grow with their own area, while the page is open", arguments: Page.allCases)
    func standardRows(page: Page) async throws {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        SettingsManager.shared.textSizes = TextSizes()
        let scene = try await Self.scene(page, isSkinned: false)
        defer { scene.close() }
        #expect(await scene.settles { Self.row(1, in: scene) != nil })
        let standard = try #require(Self.row(1, in: scene)).frame.height
        let area: WritableKeyPath<TextSizes, TextSize> = page == .search ? \.searchResults : \.songLists
        SettingsManager.shared.textSizes[keyPath: area] = .largest
        #expect(await scene.settles { (Self.row(1, in: scene)?.frame.height ?? 0) > standard * 1.25 })
        SettingsManager.shared.textSizes[keyPath: area] = .small
        #expect(await scene.settles { (Self.row(1, in: scene)?.frame.height ?? standard) < standard })
    }

    @Test("At the narrowest page, the biggest rows stay one line high and inside the page", arguments: Page.allCases, [LayoutDirection.leftToRight, .rightToLeft])
    func narrow(page: Page, direction: LayoutDirection) async throws {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        SettingsManager.shared.textSizes = TextSizes(songLists: .largest, searchResults: .largest)
        for isSkinned in [true, false] {
            let long = String(repeating: "Example song with a very long title ", count: 6)
            let songs = SongTableTests.songs(3, album: long).map { $0.replacingDisplayMetadata(title: "\(long) \($0.id)", artists: $0.artists, thumbnailURL: nil) }
            let scene = try await Self.scene(page, songs: songs, isSkinned: isSkinned, width: isSkinned ? 470 : 740, direction: direction)
            defer { scene.close() }
            #expect(await scene.settles { scene.button(containing: "song-3") != nil })
            let rows = (1 ... 3).compactMap { scene.button(containing: "song-\($0)")?.frame }
            #expect(rows.count == 3)
            #expect(Set(rows.map(\.height)).count == 1)
            #expect(rows.allSatisfy { $0.minX >= 0 && $0.maxX <= scene.window.frame.width })
            #expect(zip(rows, rows.dropFirst()).allSatisfy { $0.minY >= $1.maxY })
        }
    }

    @Test("Changing the size keeps the playing song in view, or the middle of the page when it is elsewhere", arguments: Page.long, [true, false])
    func position(page: Page, isSkinned: Bool) async throws {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        SettingsManager.shared.textSizes = TextSizes()
        let songs = SongTableTests.songs(300)
        let scene = try await Self.scene(page, songs: songs, isSkinned: isSkinned)
        defer { scene.close() }
        #expect(await scene.settles { Self.row(1, in: scene) != nil })
        await scene.harness.player.playQueue([songs[250]], startingAt: 0)
        for isPlayingShown in [false, true] {
            try await Self.scroll(scene, to: 3000)
            let shown = Self.shownRows(in: scene)
            let kept = shown[isPlayingShown ? shown.count - 2 : shown.count / 2]
            if isPlayingShown {
                await scene.harness.player.playQueue([songs[kept - 1]], startingAt: 0)
            }
            for size in [TextSize.largest, .small, .standard] {
                SettingsManager.shared.textSizes = TextSizes(songLists: size, searchResults: size)
                try await Task.sleep(for: .milliseconds(300))
                #expect(await scene.settles { Self.shownRows(in: scene).contains(kept) }, "\(kept) \(size) \(Self.shownRows(in: scene))")
            }
        }
    }

    @Test("When a song is on the page twice, the copy in view stays there", arguments: Page.long, [true, false])
    func repeatedSong(page: Page, isSkinned: Bool) async throws {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        SettingsManager.shared.textSizes = TextSizes()
        let songs = SongTableTests.songs(300).enumerated().map { index, song in
            Song(id: song.id, title: song.title, artists: song.artists, duration: song.duration, videoId: index % 100 == 0 ? "repeated" : song.videoId)
        }
        let scene = try await Self.scene(page, songs: songs, isSkinned: isSkinned)
        defer { scene.close() }
        #expect(await scene.settles { Self.row(1, in: scene) != nil })
        await scene.harness.player.playQueue([songs[0]], startingAt: 0)
        var offset: CGFloat = 1500
        while !Self.shownRows(in: scene).dropFirst(2).dropLast(2).contains(101), offset < 12000 {
            try await Self.scroll(scene, to: offset)
            offset += 100
        }
        #expect(Self.shownRows(in: scene).contains(101))
        for size in [TextSize.largest, .small, .extraLarge] {
            SettingsManager.shared.textSizes = TextSizes(songLists: size, searchResults: size)
            try await Task.sleep(for: .milliseconds(300))
            #expect(await scene.settles { Self.shownRows(in: scene).contains(101) }, "\(size) \(Self.shownRows(in: scene))")
        }
    }

    private static func header(in scene: PageScene) -> PageElement? {
        scene.elements.first { $0.label.hasPrefix("Title, ") }
    }

    private static func row(_ number: Int, in scene: PageScene) -> PageElement? {
        scene.button(containing: "Example song \(number),")
    }

    private static func shownRows(in scene: PageScene) -> [Int] {
        let window = scene.window.frame
        return scene.elements
            .filter { $0.role == NSAccessibility.Role.button.rawValue && window.contains(CGPoint(x: window.midX, y: $0.frame.midY)) }
            .compactMap { $0.label.split(separator: "Example song ").last?.prefix(while: \.isNumber) }
            .compactMap { Int($0) }.sorted()
    }

    private static func scroll(_ scene: PageScene, to offset: CGFloat) async throws {
        let scrollView = try #require(scene.scrollView)
        for _ in 0 ..< 5 {
            scrollView.contentView.scroll(to: NSPoint(x: 0, y: offset))
            scrollView.reflectScrolledClipView(scrollView.contentView)
            _ = await scene.settles { true }
            try await Task.sleep(for: .milliseconds(60))
        }
    }

    private static func scene(
        _ page: Page, songs: [Song] = SongTableTests.songs(40), isSkinned: Bool = true, width: CGFloat = PageScene.narrowWidth, direction: LayoutDirection = .leftToRight
    ) async throws -> PageScene {
        let skin = isSkinned ? try await SkinFixture.bundled() : nil
        return PageScene(skin: skin, width: width, direction: direction) { harness, path in
            self.fill(harness.client, for: page, songs: songs)
            return self.view(page, songs: songs, client: harness.client, path: path)
        }
    }

    private static let album = TestFixtures.makePlaylist(id: "MPREalbum", title: "Example album", author: TestFixtures.makeArtist(id: "UCalbum", name: "Example artist"))

    private static func fill(_ client: MockYTMusicClient, for page: Page, songs: [Song]) {
        switch page {
        case .playlist:
            let playlist = TestFixtures.makePlaylist()
            client.playlistDetails[playlist.id] = PlaylistDetail(playlist: playlist, tracks: songs)
        case .album:
            client.playlistDetails[self.album.id] = PlaylistDetail(playlist: self.album, tracks: songs)
        case .artist:
            let artist = TestFixtures.makeArtist(id: "UC-test")
            client.artistDetails[artist.id] = ArtistDetail(artist: artist, description: nil, songs: songs, thumbnailURL: nil, channelId: nil)
        case .history:
            client.sectionResponses[.history] = Musik.Page(items: [HomeSection(id: "Today", title: "Today", items: songs.map(HomeSectionItem.song))])
        case .topSongs:
            break
        case .search:
            client.searchResponse = SearchResponse(items: songs.map(SearchResultItem.song))
        }
    }

    @ViewBuilder
    private static func view(_ page: Page, songs: [Song], client: MockYTMusicClient, path: Binding<NavigationPath>) -> some View {
        switch page {
        case .playlist:
            let playlist = TestFixtures.makePlaylist()
            PlaylistDetailScreen(playlist: playlist, viewModel: PlaylistDetailViewModel(playlist: playlist, client: client))
        case .album:
            PlaylistDetailScreen(playlist: self.album, viewModel: PlaylistDetailViewModel(playlist: self.album, client: client))
        case .artist:
            let artist = TestFixtures.makeArtist(id: "UC-test")
            ArtistDetailView(artist: artist, viewModel: ArtistDetailViewModel(artist: artist, client: client))
        case .history:
            HistoryView(viewModel: HistoryViewModel(client: client), path: path)
        case .topSongs:
            let songsPage = TopSongsDestination(artistId: "UC1", artistName: "Example artist", title: "Top songs", songs: songs, songsBrowseId: nil, songsParams: nil)
            TopSongsView(viewModel: PagedViewModel(topSongs: songsPage, client: client))
        case .search:
            let search = SearchViewModel(client: client)
            SearchView(viewModel: search, path: path, focusTrigger: .constant(false)).task {
                search.query = "example"
                search.searchImmediately()
            }
        }
    }
}
