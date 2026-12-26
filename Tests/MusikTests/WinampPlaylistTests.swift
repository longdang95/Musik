import CoreGraphics
import Observation
import Testing
@testable import Musik

@Suite("Winamp playlist", .serialized, .tags(.service))
@MainActor
struct WinampPlaylistTests {
    private static let playlistButton = CGPoint(x: 253, y: 64)
    private static let titleBar = CGPoint(x: 100, y: 8)
    private static let close = CGPoint(x: 268, y: 7)

    @Test("Rows show the queue in order, with the playing song marked")
    func rows() async {
        let harness = await self.playing([
            TestFixtures.makeSong(id: "a", title: "One", artistName: "First", duration: 83),
            TestFixtures.makeSong(id: "b", title: "Two", artistName: "", duration: nil),
        ])
        defer { harness.tearDown() }
        let rows = self.playlist(harness).rows

        #expect(rows.map(\.number) == ["1.", "2."])
        #expect(rows.map(\.title) == ["First - One", "Two"])
        #expect(rows.map(\.duration) == ["1:23", ""])
        #expect(rows.map(\.isCurrent) == [true, false])
    }

    @Test("A click selects a song, and a double-click plays that entry even if the song is queued twice")
    func doubleClick() async {
        let harness = await self.playing(PlayerHarness.songs("a", "b", "a"))
        defer { harness.tearDown() }
        let playlist = self.playlist(harness)

        self.click(playlist, row: 2)
        #expect(playlist.rows.map(\.isSelected) == [false, false, true])
        #expect(await !eventually(timeout: .milliseconds(50)) { harness.player.activePlaybackQueueIndex != 0 })

        self.click(playlist, row: 2, clickCount: 2)
        #expect(await eventually { harness.player.activePlaybackQueueIndex == 2 })
        #expect(playlist.rows.map(\.isCurrent) == [false, false, true])
        #expect(harness.player.queue.map(\.videoId) == ["a", "b", "a"])
    }

    @Test("A double-click whose clicks land on different songs only selects the second one")
    func doubleClickAcrossRows() async {
        let harness = await self.playing(PlayerHarness.songs("a", "b", "c"))
        defer { harness.tearDown() }
        let playlist = self.playlist(harness)

        self.click(playlist, row: 1)
        self.click(playlist, row: 2, clickCount: 2)
        #expect(playlist.rows.map(\.isSelected) == [false, false, true])
        #expect(await !eventually(timeout: .milliseconds(50)) { harness.player.activePlaybackQueueIndex != 0 })

        self.click(playlist, row: 5)
        #expect(playlist.rows.map(\.isSelected) == Array(repeating: false, count: playlist.rows.count))
    }

    @Test("Songs added, removed and renamed elsewhere show up at once, and the selection stays with its song")
    func queueUpdates() async {
        let harness = await self.playing(PlayerHarness.songs("a", "b"))
        defer { harness.tearDown() }
        let playlist = self.playlist(harness)
        self.click(playlist, row: 1)
        let entries = harness.player.queueEntries

        await self.expectChange(of: playlist) {
            harness.player.playbackQueue.insertNext([QueueEntry(song: TestFixtures.makeSong(id: "c", title: "New"))])
        }
        #expect(playlist.rows.map(\.title) == ["Test Artist - Test Song", "Test Artist - New", "Test Artist - Test Song"])
        #expect(playlist.rows.map(\.isSelected) == [false, false, true])

        await self.expectChange(of: playlist) {
            harness.player.playbackQueue.updateSong(id: entries[1].id) { song in
                var renamed = song
                renamed.title = "Real Title"
                return renamed
            }
        }
        #expect(playlist.rows.last?.title == "Test Artist - Real Title")

        await self.expectChange(of: playlist) {
            harness.player.playbackQueue.remove { $0.id == entries[1].id }
        }
        #expect(playlist.rows.count == 2)
        #expect(playlist.rows.map(\.isSelected) == Array(repeating: false, count: playlist.rows.count))
    }

    @Test("A long queue lists only the rows in view, and scrolling stops at both ends")
    func scrolling() async {
        let harness = await self.playing(TestFixtures.makeSongs(count: 1000))
        defer { harness.tearDown() }
        let playlist = self.playlist(harness)
        #expect(playlist.rows.map(\.index) == Array(0 ... 10))

        playlist.scroll(by: 13 * 500)
        #expect(playlist.rows.map(\.index) == Array(500 ... 510))
        self.click(playlist, row: 0)
        #expect(playlist.rows.first?.isSelected == true)

        playlist.scroll(by: 1_000_000)
        #expect(playlist.rows.last?.number == "1000.")
        playlist.scroll(by: -1_000_000)
        #expect(playlist.rows.first?.number == "1.")
    }

    @Test("The scroll handle reaches both ends, and a shorter queue scrolls back into view")
    func scrollHandle() async {
        let harness = await self.playing(TestFixtures.makeSongs(count: 100))
        defer { harness.tearDown() }
        let playlist = self.playlist(harness)

        #expect(playlist.press(at: CGPoint(x: 264, y: 22)) == .control)
        #expect(playlist.rows.first?.index == 0)
        #expect(playlist.sprites.contains { $0.source.origin == CGPoint(x: 61, y: 53) })
        playlist.drag(to: CGPoint(x: 100, y: 400))
        playlist.release(at: CGPoint(x: 100, y: 400))
        #expect(playlist.rows.last?.index == 99)
        #expect(playlist.sprites.contains { $0.source.origin == CGPoint(x: 52, y: 53) && $0.frame.maxY == 165 })

        harness.player.playbackQueue.remove { $0.song.videoId != "video-0" && $0.song.videoId != "video-1" }
        #expect(playlist.rows.map(\.index) == [0, 1])
        #expect(playlist.press(at: CGPoint(x: 264, y: 22)) == .nothing)
    }

    @Test("The list moves to the playing song only when it is out of view")
    func showsCurrentSong() async {
        let harness = await self.playing(TestFixtures.makeSongs(count: 100), startingAt: 50)
        defer { harness.tearDown() }
        let playlist = self.playlist(harness)

        playlist.showCurrentSong()
        #expect(playlist.rows.contains { $0.index == 50 && $0.isCurrent })
        let first = playlist.rows.first?.index

        await harness.player.playFromQueue(at: 52)
        playlist.showCurrentSong()
        #expect(playlist.rows.first?.index == first)

        await harness.player.playFromQueue(at: 99)
        playlist.showCurrentSong()
        #expect(playlist.rows.last?.isCurrent == true)
    }

    @Test("Missing names get a placeholder and endless ones are cut")
    func unusualNames() async throws {
        let harness = await self.playing([
            TestFixtures.makeSong(id: "a", title: " ", artistName: ""),
            TestFixtures.makeSong(id: "b", title: "", artistName: "Someone"),
            TestFixtures.makeSong(id: "c", title: String(repeating: "e\u{301}", count: 50000), artistName: ""),
            TestFixtures.makeSong(id: "d", title: "أغنية", artistName: "فيروز"),
        ])
        defer { harness.tearDown() }
        let titles = self.playlist(harness).rows.map(\.title)

        try #require(titles.count == 4)
        #expect(titles[0] == "Unknown")
        #expect(titles[1] == "Someone")
        #expect(titles[2].unicodeScalars.count == 300)
        #expect(titles[3] == "فيروز - أغنية")
    }

    @Test("PL opens and closes the playlist, and so does the playlist's own close button")
    func openAndClose() throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let themes = ThemeStore(settings: isolated.make())
        var otherActions = 0
        let other = { otherActions += 1 }
        let links = WinampPlayer.AppLinks(showSearch: other, showEqualizer: other, showLyrics: other)
        let winamp = WinampPlayer(player: harness.player, actions: .init(minimize: other, close: other, app: links), themes: themes)
        let lit = CGRect(x: 23, y: 73, width: 23, height: 12)
        #expect(!winamp.sprites.contains { $0.source == lit })

        winamp.press(at: Self.playlistButton)
        winamp.release(at: Self.playlistButton)
        #expect(themes.winampLayout.isPlaylistOpen)
        #expect(winamp.sprites.contains { $0.source == lit })

        let playlist = WinampPlaylist(player: harness.player, themes: themes)
        #expect(playlist.press(at: Self.titleBar) == .windowDrag)
        playlist.release(at: Self.titleBar)
        playlist.press(at: Self.close)
        playlist.release(at: Self.titleBar)
        #expect(themes.winampLayout.isPlaylistOpen)
        playlist.press(at: Self.close)
        playlist.release(at: Self.close)
        #expect(!themes.winampLayout.isPlaylistOpen)
        #expect(otherActions == 0)
    }

    @Test("VoiceOver can read the controls and scroll by pages")
    func accessibility() async throws {
        let harness = await self.playing(TestFixtures.makeSongs(count: 100))
        defer { harness.tearDown() }
        let playlist = self.playlist(harness)
        #expect(playlist.controls.map(\.control.label) == ["Scroll Queue", "Hide Queue"])

        let scroll = try #require(playlist.controls.first)
        #expect(scroll.control.value == "1 / 100")
        scroll.adjust(by: scroll.slider?.step ?? 0)
        #expect(playlist.controls.first?.control.value == "11 / 100")
    }

    private func playing(_ songs: [Song], startingAt index: Int = 0) async -> PlayerHarness {
        let harness = PlayerHarness()
        await harness.player.playQueue(songs, startingAt: index)
        harness.confirm()
        harness.web.reset()
        return harness
    }

    private func playlist(_ harness: PlayerHarness) -> WinampPlaylist {
        WinampPlaylist(player: harness.player, themes: .shared)
    }

    private func click(_ playlist: WinampPlaylist, row: Int, clickCount: Int = 1) {
        let point = CGPoint(x: 100, y: 29 + 13 * row)
        playlist.press(at: point, clickCount: clickCount)
        playlist.release(at: point)
    }

    private func expectChange(of playlist: WinampPlaylist, _ change: @MainActor () -> Void) async {
        await confirmation { changed in
            withObservationTracking {
                _ = playlist.rows
            } onChange: {
                changed()
            }
            change()
        }
    }
}
