import Testing
@testable import Musik

@Suite("Mini player lyrics", .serialized, .tags(.service))
@MainActor
struct MiniPlayerLyricsTests {
    @Test("The Winamp window draws the song list and lyrics, and follows the lyrics only while they can be seen")
    func lyrics() async throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let player = harness.player
        await player.playQueue([TestFixtures.makeSong(id: "a", title: "Song")], startingAt: 0)
        harness.confirm()
        let themes = harness.makeThemes()
        try await themes.select(#require(themes.themes.last))
        themes.winampLayout.isPlaylistOpen = true
        let service = SyncedLyricsService(providers: [StubLyricsProvider(["Song": "[00:00.00]One\n[00:05.00]Two"])])
        let scene = MiniPlayerScene(harness, themes: themes, lyrics: service)
        defer { scene.controller.close() }
        #expect(await scene.draws(standard: false))
        #expect(await eventually { scene.first(WinampPlaylistPointerView.self)?.playlist?.isShowingLyrics == false })
        #expect(!player.lyricsTimeline.isActive)

        themes.winampLayout.isLyricsOpen = true
        #expect(await eventually { player.lyricsTimeline.isActive && player.currentLyricsLineIndex == 0 })
        #expect(await eventually { scene.lyrics?.lineControls.map(\.control.label) == ["One", "Two"] })

        player.isMiniPlayerMiniaturized = true
        #expect(await eventually { !player.lyricsTimeline.isActive })
        player.isMiniPlayerMiniaturized = false
        #expect(await eventually { player.lyricsTimeline.isActive })

        themes.winampLayout.showList()
        #expect(await eventually { !player.lyricsTimeline.isActive })
    }

    @Test("Another song's lyrics replace the open ones and start at their own line")
    func songChange() async throws {
        let harness = await Self.playing()
        defer { harness.tearDown() }
        let themes = try await Self.themesWithLyrics(harness)
        let scene = MiniPlayerScene(harness, themes: themes, lyrics: Self.service())
        defer { scene.controller.close() }
        harness.confirm(progress: 6)
        #expect(await eventually { scene.lyrics?.lineControls.map(\.control.label) == ["One", "Two"] && scene.lyrics?.currentLine == 1 })

        await harness.player.next()
        harness.confirm(progress: 1)
        #expect(await eventually { scene.lyrics?.lineControls.map(\.control.label) == ["Three", "Four", "Five"] })
        #expect(await eventually { scene.lyrics?.currentLine == 0 })
    }

    @Test("The lyrics stay open from skin to skin, and come back after Default")
    func themeChange() async throws {
        let harness = await Self.playing()
        defer { harness.tearDown() }
        let themes = try await Self.themesWithLyrics(harness)
        let scene = MiniPlayerScene(harness, themes: themes, lyrics: Self.service())
        defer { scene.controller.close() }
        let player = harness.player
        #expect(await eventually { player.lyricsTimeline.isActive && scene.lyrics?.lineControls.count == 2 })

        await themes.select(themes.themes[1])
        #expect(await scene.draws(standard: false))
        #expect(themes.winampLayout.isLyricsOpen)
        #expect(await eventually { player.lyricsTimeline.isActive && scene.lyrics?.lineControls.count == 2 })

        await themes.select(.standard)
        #expect(await scene.draws(standard: true))
        #expect(await eventually { !player.lyricsTimeline.isActive })

        try await themes.select(#require(themes.themes.last))
        #expect(await scene.draws(standard: false))
        #expect(await eventually { player.lyricsTimeline.isActive && scene.lyrics?.lineControls.count == 2 })
    }

    @Test("Lyrics are looked up once the real title is known, never under the placeholder", arguments: [true, false])
    func placeholderTitle(isWinamp: Bool) async throws {
        let harness = await Self.playing()
        defer { harness.tearDown() }
        let player = harness.player
        let themes = try await Self.themesWithLyrics(harness)
        if !isWinamp {
            await themes.select(.standard)
            player.miniPlayerPanel = .lyrics
        }
        let provider = Self.provider()
        let service = SyncedLyricsService(providers: [provider])
        let scene = MiniPlayerScene(harness, themes: themes, lyrics: service)
        defer { scene.controller.close() }
        #expect(await eventually { service.timedLyrics?.lines.map(\.text) == ["One", "Two"] })

        player.currentTrack = .placeholder(videoId: "b")
        try await Task.sleep(for: .milliseconds(100))
        #expect(provider.searches.count == 1)
        #expect(service.isLoading(for: player.currentTrack))

        player.currentTrack = TestFixtures.makeSong(id: "b", title: "Other")
        #expect(await eventually { service.timedLyrics?.lines.map(\.text) == ["Three", "Four", "Five"] })
        #expect(provider.searches.count == 2)
    }

    private static func provider() -> StubLyricsProvider {
        StubLyricsProvider(["Song": "[00:00.00]One\n[00:05.00]Two", "Other": "[00:00.00]Three\n[00:07.00]Four\n[00:09.00]Five"])
    }

    private static func service() -> SyncedLyricsService {
        SyncedLyricsService(providers: [self.provider()])
    }

    private static func playing() async -> PlayerHarness {
        let harness = PlayerHarness()
        let songs = [("a", "Song"), ("b", "Other")].map { TestFixtures.makeSong(id: $0, title: $1) }
        await harness.player.playQueue(songs, startingAt: 0)
        harness.confirm()
        return harness
    }

    private static func themesWithLyrics(_ harness: PlayerHarness) async throws -> ThemeStore {
        let themes = harness.makeThemes()
        try await themes.select(#require(themes.themes.last))
        themes.winampLayout.isLyricsOpen = true
        return themes
    }
}
