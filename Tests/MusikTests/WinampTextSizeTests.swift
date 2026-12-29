import AppKit
import Testing
@testable import Musik

@Suite("Winamp text size", .serialized, .tags(.service))
@MainActor
struct WinampTextSizeTests {
    @Test("Bigger text gives taller rows in the main window, and the mini player keeps its own", arguments: [TextSize.large, .extraLarge, .largest])
    func rows(size: TextSize) async {
        let harness = await Self.playing(TestFixtures.makeSongs(count: 1000))
        defer { harness.tearDown() }
        let themes = harness.makeThemes()
        let main = WinampPlaylist(harness.makeWinamp(themes: themes, place: .mainWindow))
        let mini = WinampPlaylist(harness.makeWinamp(themes: themes))
        #expect(main.rows.count == 11)
        themes.settings.textSizes.queueAndLyrics = size
        #expect(main.rows.count < 11)
        #expect(mini.rows.count == 11)
        main.scroll(by: 1_000_000)
        #expect(main.rows.last?.index == 999)
        #expect(mini.rows.first?.index == 0)
    }

    @Test("Other areas don't change the Winamp playlist")
    func otherAreas() async {
        let harness = await Self.playing(TestFixtures.makeSongs(count: 50))
        defer { harness.tearDown() }
        let themes = harness.makeThemes()
        let main = WinampPlaylist(harness.makeWinamp(themes: themes, place: .mainWindow))
        themes.settings.textSizes = TextSizes(songLists: .largest, searchResults: .largest, sidebar: .largest)
        #expect(main.rows.count == 11)
    }

    @Test("The main window puts the title first at every size but Standard, on screen and for VoiceOver")
    func titleOrder() async {
        let harness = await Self.playing([TestFixtures.makeSong(id: "a", title: "Example song", artistName: "Example artist")])
        defer { harness.tearDown() }
        let themes = harness.makeThemes()
        let main = WinampPlaylist(harness.makeWinamp(themes: themes, place: .mainWindow))
        let mini = WinampPlaylist(harness.makeWinamp(themes: themes))
        for size in TextSize.allCases {
            themes.settings.textSizes.queueAndLyrics = size
            #expect(main.rows.map(\.title) == [size == .standard ? "Example artist - Example song" : "Example song - Example artist"])
            #expect(mini.rows.map(\.title) == ["Example artist - Example song"])
        }

        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        await AppWindowScene.run { scene in
            await scene.player.playQueue([TestFixtures.makeSong(id: "a", title: "Example song", artistName: "Example artist")], startingAt: 0)
            scene.confirm()
            let row = { scene.elements.first { $0.identifier == AccessibilityID.MiniPlayer.queueRow(index: 0) }?.label }
            #expect(await scene.settles { row() == "Example artist - Example song" })
            SettingsManager.shared.textSizes.queueAndLyrics = .largest
            #expect(await scene.settles { row() == "Example song - Example artist" })
        }
    }

    @Test("After a size change, playing another song that is already in view leaves the list where it is")
    func nextSong() async throws {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        SettingsManager.shared.textSizes = TextSizes()
        try await AppWindowScene.run { scene in
            await scene.player.playQueue(TestFixtures.makeSongs(count: 200), startingAt: 100)
            scene.confirm()
            let playlist = try #require(await scene.playlistArea()?.playlist)
            await scene.draws()
            let rows = Int(playlist.layout.listFrame.height / 13)
            playlist.scroll(by: -1_000_000)
            playlist.scroll(by: CGFloat(101 - rows) * 13)
            let isShown = playlist.rows.contains(where: \.isCurrent)
            #expect(isShown)
            SettingsManager.shared.textSizes.queueAndLyrics = .largest
            await scene.draws()
            let offset = playlist.offset
            let index = try #require(playlist.rows.dropFirst(2).first?.index)
            await scene.player.playFromQueue(at: index)
            scene.confirm()
            await scene.draws()
            #expect(playlist.rows.first(where: \.isCurrent)?.index == index)
            #expect(playlist.offset == offset)
        }
    }

    @Test("Clicks, right-clicks and double-clicks hit the row that is drawn there", arguments: TextSize.allCases)
    func clicks(size: TextSize) async {
        let harness = await Self.playing(TestFixtures.makeSongs(count: 100))
        defer { harness.tearDown() }
        let themes = harness.makeThemes()
        themes.settings.textSizes.queueAndLyrics = size
        let playlist = WinampPlaylist(harness.makeWinamp(themes: themes, place: .mainWindow))
        playlist.scroll(by: 300)
        let rows = playlist.rows
        let index = rows[2].index
        let frame = Self.frame(of: rows[2], in: playlist)
        for y in [frame.minY + 1, frame.maxY - 1] {
            playlist.press(at: CGPoint(x: 100, y: y), clickCount: 1)
            #expect(playlist.rows.filter(\.isSelected).map(\.index) == [index])
        }

        let below = Self.frame(of: rows[3], in: playlist)
        #expect(playlist.menu(at: CGPoint(x: 100, y: below.midY)).first?.title == "Play")
        #expect(playlist.rows.filter(\.isSelected).map(\.index) == [index + 1])
        playlist.press(at: CGPoint(x: 100, y: below.midY), clickCount: 2)
        #expect(await eventually { harness.player.activePlaybackQueueIndex == index + 1 })
    }

    @Test("Changing the size keeps the playing song in view, or the first row when the list was scrolled away from it")
    func position() async {
        let harness = await Self.playing(TestFixtures.makeSongs(count: 200), at: 100)
        defer { harness.tearDown() }
        let themes = harness.makeThemes()
        let playlist = WinampPlaylist(harness.makeWinamp(themes: themes, place: .mainWindow))
        playlist.showCurrentSong()
        playlist.scroll(by: -60)
        let isShown = playlist.rows.contains(where: \.isCurrent)
        #expect(isShown)
        for size in [TextSize.largest, .small, .extraLarge, .standard] {
            themes.settings.textSizes.queueAndLyrics = size
            let current = playlist.rows.first(where: \.isCurrent).map { Self.frame(of: $0, in: playlist) }
            #expect(current.map { playlist.layout.listFrame.contains($0) } == true)
        }

        playlist.scroll(by: -1_000_000)
        playlist.scroll(by: 13 * 40)
        for size in [TextSize.largest, .small, .standard] {
            themes.settings.textSizes.queueAndLyrics = size
            #expect(playlist.rows.first?.index == 40)
        }
    }

    @Test("Bigger lyrics use the system font, wrap inside the list and keep the click areas on their lines")
    func lyrics() async throws {
        let harness = await Self.playing(PlayerHarness.songs("a"))
        defer { harness.tearDown() }
        let themes = harness.makeThemes()
        try await themes.select(#require(themes.themes.last))
        themes.mainWindowShowsLyrics = true
        let service = SyncedLyricsService(providers: [])
        service.currentLyrics = .synced(Self.synced(count: 60))
        let playlist = WinampPlaylist(harness.makeWinamp(themes: themes, lyrics: service, place: .mainWindow))
        let lyrics = playlist.lyrics
        service.follow(harness.player)
        defer { harness.player.lyricsTimeline.stop() }
        harness.confirm(progress: 61)
        lyrics.showCurrentLine()
        #expect(lyrics.layout.lines.flatMap(\.rows).allSatisfy { $0.font != nil })
        let standard = lyrics.layout.height

        themes.settings.textSizes.queueAndLyrics = .largest
        #expect(lyrics.layout.height > standard * 1.5)
        #expect(lyrics.layout.lines.flatMap(\.rows).allSatisfy { $0.font == nil && $0.width <= WinampLyricsLayout.width })
        lyrics.showCurrentLine()
        let selected = playlist.controls.first(where: \.isSelected)
        let current = try #require(selected)
        #expect(current.control.label.hasPrefix("Line 30"))
        #expect(abs(current.frame.midY - playlist.layout.listFrame.midY) <= 1)
        #expect(current.frame.height == lyrics.layout.lines[30].height)

        harness.web.reset()
        let next = try #require(playlist.controls.first { $0.control.label.hasPrefix("Line 31") })
        playlist.press(at: CGPoint(x: 100, y: next.frame.midY))
        playlist.release(at: CGPoint(x: 100, y: next.frame.midY))
        #expect(await eventually { harness.web.calls == [.seek(62)] })
    }

    @Test("A long title ends in an ellipsis inside its column, and the skin font keeps it whole", arguments: TextSize.allCases)
    func longTitle(size: TextSize) {
        let metrics = WinampTextMetrics(size)
        let long = "Example artist - A sample title that is much too long for the column"
        let cut = metrics.cut(long, to: 150)
        #expect(metrics.cut("Demo", to: 150) == "Demo")
        if size == .standard {
            #expect(cut == long)
        } else {
            #expect(cut.hasSuffix("…") && cut.hasPrefix("Example artist"))
            #expect(metrics.width(of: cut) <= 150)
        }
    }

    @Test("Changing the size keeps the first visible line of unsynced lyrics")
    func plainLyrics() async {
        let harness = await Self.playing(PlayerHarness.songs("a"))
        defer { harness.tearDown() }
        let themes = harness.makeThemes()
        themes.mainWindowShowsLyrics = true
        let service = SyncedLyricsService(providers: [])
        service.currentLyrics = .plain(Lyrics(text: (0 ..< 200).map(Self.line).joined(separator: "\n"), source: nil))
        let playlist = WinampPlaylist(harness.makeWinamp(themes: themes, lyrics: service, place: .mainWindow))
        playlist.scroll(by: playlist.lyrics.layout.lines[90].top + 1)
        for size in [TextSize.largest, .small, .standard] {
            themes.settings.textSizes.queueAndLyrics = size
            #expect(playlist.lyrics.visibleLines.first?.id == 90)
        }
    }

    @Test("In the window, a new size moves the open list to the playing song and the open lyrics to the current line")
    func window() async throws {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        try await AppWindowScene.run { scene in
            await scene.player.playQueue(TestFixtures.makeSongs(count: 100), startingAt: 44)
            scene.confirm()
            let area = try #require(await scene.playlistArea())
            let playlist = try #require(area.playlist)
            await scene.draws()
            playlist.scroll(by: -1_000_000)
            playlist.scroll(by: 45 * playlist.metrics.rowHeight - playlist.layout.listFrame.height)
            #expect(playlist.rows.last?.index == 44)
            SettingsManager.shared.textSizes.queueAndLyrics = .largest
            #expect(await scene.settles { scene.elements.contains { $0.identifier == AccessibilityID.MiniPlayer.queueRow(index: 44) } })

            ThemeStore.shared.mainWindowShowsLyrics = true
            await scene.showAfterLookup(.synced(Self.synced(count: 60)))
            #expect(await scene.settles { playlist.lyrics.currentLine == 5 && playlist.controls.contains(where: \.isSelected) })
            playlist.scroll(by: 1_000_000)
            let isShown = playlist.controls.contains(where: \.isSelected)
            #expect(!isShown)
            SettingsManager.shared.textSizes.queueAndLyrics = .large
            #expect(await scene.settles { playlist.controls.contains(where: \.isSelected) })
        }
    }

    private static func frame(of row: WinampPlaylistRow, in playlist: WinampPlaylist) -> CGRect {
        let list = playlist.layout.listFrame
        let height = playlist.metrics.rowHeight
        return CGRect(x: list.minX, y: list.minY + CGFloat(row.index) * height - playlist.offset, width: list.width, height: height)
    }

    private static func line(_ index: Int) -> String {
        "Line \(index)" + (index % 3 == 0 ? " is a longer placeholder that has to wrap onto one more row" : "")
    }

    private static func synced(count: Int) -> SyncedLyrics {
        SyncedLyrics(lines: (0 ..< count).map { SyncedLyricLine(timeInMs: $0 * 2000, duration: 2000, text: self.line($0)) }, source: "Test")
    }

    private static func playing(_ songs: [Song], at index: Int = 0) async -> PlayerHarness {
        let harness = PlayerHarness()
        await harness.player.playQueue(songs, startingAt: index)
        harness.confirm()
        harness.web.reset()
        return harness
    }
}
