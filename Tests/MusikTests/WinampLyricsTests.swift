import CoreGraphics
import Testing
@testable import Musik

@Suite("Winamp lyrics", .serialized, .tags(.service))
@MainActor
struct WinampLyricsTests {
    private static let lyricsButton = CGPoint(x: 230, y: 49)
    private static let playlistButton = CGPoint(x: 253, y: 64)
    private static let close = CGPoint(x: 268, y: 7)

    @Test("Lyrics opens the lower window, and pressing it again returns to what was there", arguments: [false, true])
    func lyricsButton(isPlaylistOpen: Bool) {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()
        winamp.themes.winampLayout.isPlaylistOpen = isPlaylistOpen
        #expect(winamp.sprites.contains(.face(.lyrics)))

        self.click(winamp, Self.lyricsButton)
        #expect(winamp.themes.winampLayout.isLyricsOpen)
        #expect(winamp.themes.winampLayout.size == CGSize(width: 550, height: 638))
        #expect(winamp.sprites.contains(.face(.lyrics, isOn: true)))
        #expect(self.values(winamp) == ["Lyrics": "On", "Queue": "Off"])

        self.click(winamp, Self.lyricsButton)
        #expect(!winamp.themes.winampLayout.isLyricsOpen)
        #expect(winamp.themes.winampLayout.isPlaylistOpen == isPlaylistOpen)
        #expect(self.values(winamp) == ["Lyrics": "Off", "Queue": isPlaylistOpen ? "On" : "Off"])
    }

    @Test("PL switches from the lyrics to the song list, and then closes it")
    func playlistButton() {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()
        self.click(winamp, Self.lyricsButton)

        self.click(winamp, Self.playlistButton)
        #expect(self.values(winamp) == ["Lyrics": "Off", "Queue": "On"])
        self.click(winamp, Self.playlistButton)
        #expect(winamp.themes.winampLayout.size == CGSize(width: 550, height: 232))
    }

    @Test("The close button closes the lower window, whether or not the song list was open before the lyrics", arguments: [false, true])
    func closeButton(isPlaylistOpen: Bool) {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()
        winamp.themes.winampLayout.isPlaylistOpen = isPlaylistOpen
        self.click(winamp, Self.lyricsButton)
        let playlist = WinampPlaylist(winamp)
        let close = playlist.controls.first { $0.id == AccessibilityID.MiniPlayer.queueCloseButton }
        #expect(close?.control.label == "Hide Lyrics")

        self.click(playlist, Self.close)
        #expect(!winamp.themes.winampLayout.isLowerWindowOpen)
    }

    @Test("Opening the lyrics extends the Winamp player at both sizes, and is remembered")
    func winampLyricsSizes() async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let themes = ThemeStore(settings: isolated.make())
        try await themes.select(#require(themes.themes.last))
        let playerService = PlayerService()
        #expect(MiniPlayerContent(player: playerService, themes: themes).size == CGSize(width: 550, height: 232))

        themes.winampLayout.isLyricsOpen = true
        #expect(MiniPlayerContent(player: playerService, themes: themes).size == CGSize(width: 550, height: 638))
        themes.winampLayout.isDoubleSize = false

        let relaunched = ThemeStore(settings: isolated.make())
        #expect(relaunched.winampLayout.isLyricsOpen)
        #expect(!relaunched.winampLayout.isPlaylistOpen)
        #expect(MiniPlayerContent(player: playerService, themes: relaunched).size == CGSize(width: 275, height: 319))
    }

    @Test("Nothing playing, loading and missing lyrics each show a message")
    func messages() async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let gate = AsyncGate()
        let service = SyncedLyricsService(providers: [GatedProvider(gate: gate)])
        let lyrics = self.lyrics(harness, service: service)
        #expect(lyrics.content == .message("No Song Playing"))

        await harness.player.playQueue(PlayerHarness.songs("a"), startingAt: 0)
        let load = Task { await service.load(TestFixtures.makeSong(id: "a"), client: harness.client) }
        #expect(await eventually { lyrics.content == .message("Loading lyrics...") })
        await gate.open()
        await load.value
        #expect(lyrics.content == .message("No Lyrics Available"))
        #expect(lyrics.lineControls.isEmpty)
    }

    @Test("Synced lyrics mark the current line and keep it in view, and a click on a line seeks to it")
    func synced() async throws {
        let harness = await self.playing()
        defer { harness.tearDown() }
        let service = SyncedLyricsService(providers: [])
        service.currentLyrics = .synced(Self.synced(count: 60))
        let winamp = harness.makeWinamp(lyrics: service)
        winamp.themes.winampLayout.isLyricsOpen = true
        let playlist = WinampPlaylist(winamp)
        #expect(playlist.controls.first?.control.label == "Line 0")
        #expect(playlist.controls.filter(\.isSelected).isEmpty)

        defer { harness.player.lyricsTimeline.stop() }
        service.follow(harness.player)
        harness.confirm(progress: 61)
        harness.web.reset()
        playlist.lyrics.showCurrentLine()
        let selected = playlist.controls.first(where: \.isSelected)
        let current = try #require(selected)
        #expect(current.control.label == "Line 30")
        #expect(abs(current.frame.midY - WinampLayout().listFrame.midY) <= 1)

        let next = try #require(playlist.controls.first { $0.control.label == "Line 32" })
        self.click(playlist, CGPoint(x: 100, y: next.frame.midY))
        #expect(await eventually { harness.web.calls == [.seek(64)] })
    }

    @Test("New lyrics start at the top until their own position is known, not at the previous song's line")
    func newLyricsPosition() async {
        let harness = await self.playing()
        defer { harness.tearDown() }
        let service = SyncedLyricsService(providers: [])
        let lyrics = self.lyrics(harness, service: service)
        defer { harness.player.lyricsTimeline.stop() }
        service.currentLyrics = .synced(Self.synced(count: 60))
        service.follow(harness.player)
        harness.confirm(progress: 61)
        lyrics.showCurrentLine()
        #expect(lyrics.currentLine == 30)

        service.currentLyrics = .synced(Self.synced(count: 40))
        lyrics.showCurrentLine()
        #expect(lyrics.currentLine == nil)
        #expect(lyrics.visibleLines.first?.text == "Line 0")
        service.follow(harness.player)
        lyrics.showCurrentLine()
        #expect(lyrics.currentLine == 30)
        #expect(lyrics.visibleLines.first?.text != "Line 0")

        harness.player.lyricsTimeline.stop()
        #expect(lyrics.currentLine == nil)
    }

    @Test("A song that has no title yet shows that lyrics are loading, not the previous song's lyrics")
    func placeholderTitle() async {
        let harness = await self.playing()
        defer { harness.tearDown() }
        let service = SyncedLyricsService(providers: [])
        let previous = Self.synced(count: 3)
        service.currentLyrics = .synced(previous)
        let lyrics = self.lyrics(harness, service: service)

        harness.player.currentTrack = .placeholder(videoId: "b")
        #expect(lyrics.content == .message("Loading lyrics..."))
        harness.player.currentTrack = TestFixtures.makeSong(id: "b")
        #expect(lyrics.content == .synced(previous))
    }

    @Test("Synced lines in another script show how they are read under them, as part of the same line")
    func romanized() async {
        let harness = await self.playing()
        defer { harness.tearDown() }
        let themes = harness.makeThemes()
        let service = SyncedLyricsService(providers: [])
        let lyrics = self.lyrics(harness, themes: themes, service: service)
        let long = String(repeating: "안녕 ", count: 40)
        service.currentLyrics = .synced(SyncedLyrics(lines: ["안녕", "First line", long].enumerated().map {
            SyncedLyricLine(timeInMs: $0 * 2000, duration: 2000, text: $1)
        }, source: "Test"))

        let lines = lyrics.layout.lines
        #expect(lines[0].rows.map(\.text) == ["안녕", "annyeong"])
        #expect(lines[0].rows.map(\.isRomanized) == [false, true])
        #expect(lyrics.lineControls.first?.frame.height == 26)
        #expect(lines[1].rows.map(\.text) == ["First line"])
        let romanized = lines[2].rows.filter(\.isRomanized)
        #expect(romanized.count > 1)
        #expect(romanized.allSatisfy { $0.width <= WinampLyricsLayout.width })
        #expect(Self.letters(romanized.map(\.text).joined()) == String(repeating: "ANNYEONG", count: 40))

        themes.settings.romanizationEnabled = false
        #expect(lyrics.layout.lines[0].rows.map(\.text) == ["안녕"])
        themes.settings.romanizationEnabled = true
        service.currentLyrics = .plain(Lyrics(text: "안녕", source: nil))
        #expect(lyrics.layout.lines[0].rows.map(\.text) == ["안녕"])
    }

    @Test("Unsynced lyrics scroll to both ends with the wheel and the scroll handle, and start over for other lyrics")
    func plain() async {
        let harness = await self.playing()
        defer { harness.tearDown() }
        let service = SyncedLyricsService(providers: [])
        service.currentLyrics = .plain(Lyrics(text: (0 ..< 50).map { "Line \($0)" }.joined(separator: "\n"), source: "Source: Someone"))
        let winamp = harness.makeWinamp(lyrics: service)
        winamp.themes.winampLayout.isLyricsOpen = true
        let playlist = WinampPlaylist(winamp)
        let lyrics = playlist.lyrics
        #expect(lyrics.visibleLines.first?.text == "Line 0")
        #expect(playlist.controls.prefix(2).map(\.control.label) == ["Scroll Lyrics", "Hide Lyrics"])

        playlist.scroll(by: 1_000_000)
        #expect(lyrics.visibleLines.last?.text == "Source: Someone")
        #expect(playlist.controls.first?.control.value == "100%")
        playlist.press(at: CGPoint(x: 264, y: 160))
        playlist.release(at: CGPoint(x: 264, y: 0))
        #expect(lyrics.visibleLines.first?.text == "Line 0")

        playlist.scroll(by: 200)
        #expect(lyrics.visibleLines.first?.text != "Line 0")
        service.currentLyrics = .plain(Lyrics(text: (0 ..< 50).map { "Other \($0)" }.joined(separator: "\n"), source: nil))
        #expect(lyrics.visibleLines.first?.text == "Other 0")
        service.currentLyrics = .plain(Lyrics(text: "Short", source: nil))
        #expect(lyrics.visibleLines.map(\.text) == ["Short"])
        #expect(playlist.press(at: CGPoint(x: 264, y: 22)) == .nothing)
    }

    @Test("Long lines wrap at both sizes without losing text, and one song never mixes fonts", arguments: [true, false])
    func wrapping(isDoubleSize: Bool) async throws {
        let harness = await self.playing()
        defer { harness.tearDown() }
        let themes = harness.makeThemes()
        try await themes.select(#require(themes.themes.last))
        themes.winampLayout.isDoubleSize = isDoubleSize
        let service = SyncedLyricsService(providers: [])
        let lyrics = self.lyrics(harness, themes: themes, service: service)
        let english = "A long placeholder line that has to wrap onto another row \(String(repeating: "a", count: 60))"
        let vietnamese = String(repeating: "Dòng thử nghiệm ", count: 8)
        let japanese = String(repeating: "一行目のテスト", count: 8)

        for (text, usesSkinFont) in [(english, true), ("\(vietnamese)\nSecond line\n\(japanese)", false)] {
            service.currentLyrics = .plain(Lyrics(text: text, source: nil))
            let lines = lyrics.layout.lines
            #expect(lines.first.map(\.rows.count).map { $0 > 1 } == true)
            #expect(lines.last.map(\.rows.count).map { $0 > 1 } == true)
            for line in lines {
                #expect(line.rows.allSatisfy { ($0.font != nil) == usesSkinFont })
                #expect(line.rows.allSatisfy { $0.width <= WinampLyricsLayout.width })
                #expect(Self.letters(line.rows.map(\.text).joined()) == Self.letters(line.text))
            }
        }
    }

    private static func letters(_ text: String) -> String {
        text.uppercased().filter { !$0.isWhitespace }
    }

    private static func synced(count: Int) -> SyncedLyrics {
        SyncedLyrics(lines: (0 ..< count).map { SyncedLyricLine(timeInMs: $0 * 2000, duration: 2000, text: "Line \($0)") }, source: "Test")
    }

    private func playing() async -> PlayerHarness {
        let harness = PlayerHarness()
        await harness.player.playQueue(PlayerHarness.songs("a"), startingAt: 0)
        harness.confirm()
        harness.web.reset()
        return harness
    }

    private func lyrics(_ harness: PlayerHarness, themes: ThemeStore? = nil, service: SyncedLyricsService) -> WinampLyrics {
        WinampLyrics(harness.makeWinamp(themes: themes, lyrics: service))
    }

    private func values(_ winamp: WinampPlayer) -> [String: String] {
        let controls = winamp.controls.map(\.control).filter { ["Lyrics", "Queue"].contains($0.label) }
        return Dictionary(uniqueKeysWithValues: controls.map { ($0.label, $0.value ?? "") })
    }

    private func click(_ model: some WinampPointerModel, _ point: CGPoint) {
        model.press(at: point, clickCount: 1)
        model.release(at: point)
    }
}

private struct GatedProvider: LyricsProvider {
    let name = "Gated"
    let gate: AsyncGate

    func search(info _: LyricsSearchInfo) async -> LyricResult {
        await self.gate.wait()
        return .unavailable
    }
}
