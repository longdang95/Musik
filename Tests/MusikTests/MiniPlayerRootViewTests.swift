import AppKit
import Testing
@testable import Musik

@Suite("Mini player root view", .serialized, .tags(.service))
@MainActor
struct MiniPlayerRootViewTests {
    @Test("The mini player draws Default, a skin and Default again", arguments: [
        PlayerPresentation.MiniPlayerPanel.compact, .expanded, .lyrics,
    ])
    func switchesThemes(panel: PlayerPresentation.MiniPlayerPanel) async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let themes = ThemeStore(settings: isolated.make())
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        harness.player.miniPlayerPanel = panel
        let scene = MiniPlayerScene(harness, themes: themes)
        defer { scene.controller.close() }

        #expect(await scene.draws(standard: true))
        try await themes.select(#require(themes.themes.last))
        #expect(await scene.draws(standard: false))
        await themes.select(.standard)
        #expect(await scene.draws(standard: true))
    }

    @Test("The Main Window button closes the mini player and asks for the main window")
    func mainWindowButton() async throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let themes = harness.makeThemes()
        try await themes.select(#require(themes.themes.last))
        let scene = MiniPlayerScene(harness, themes: themes)
        defer { scene.controller.close() }
        #expect(await scene.draws(standard: false))
        let area = try #require(scene.first(WinampPointerView.self))

        try MiniPlayerScene.click(area, at: NSPoint(x: 506, y: 98))

        #expect(harness.player.presentation.consumeMiniPlayerMainWindowRestoreRequest())
        #expect(!scene.window.isVisible)
    }

    @Test("More opens the default player's song menu under its button, and AirPlay opens its picker at its own")
    func playlistButtons() async throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let auth = harness.signIn()
        await harness.player.playQueue(PlayerHarness.songs("a"), startingAt: 0)
        harness.confirm()
        let themes = harness.makeThemes()
        try await themes.select(#require(themes.themes.last))
        themes.winampLayout.isPlaylistOpen = true
        let scene = MiniPlayerScene(harness, themes: themes, auth: auth)
        defer { scene.controller.close() }
        #expect(await scene.draws(standard: false))
        let area = try #require(scene.first(WinampPlaylistPointerView.self))
        var opened: (titles: [String], corner: NSPoint)?
        area.popUp = { menu, corner, _ in opened = (menu.items.map(\.title), corner) }

        try MiniPlayerScene.click(area, at: NSPoint(x: 224, y: 364))
        let expected = ["Like", "Dislike", "Start Radio", "Add to Library", "Add to Playlist", "Share", "Play Next", "Add to Queue"]
        #expect(opened?.titles.filter(expected.contains) == expected)
        #expect(opened?.corner == NSPoint(x: 202, y: 382))

        try MiniPlayerScene.click(area, at: NSPoint(x: 108, y: 364))
        #expect(harness.web.calls.contains(.airPlayPicker))
        #expect(harness.web.airPlayPoint == scene.window.convertPoint(toScreen: area.convert(NSPoint(x: 108, y: 364), to: nil)))
    }

    @Test("Returning to the main window works in both modes and keeps the music playing", arguments: [
        PlayerPresentation.MiniPlayerMode.auxiliary,
        .switchFromMainWindow,
    ])
    func returnsToMainWindow(mode: PlayerPresentation.MiniPlayerMode) async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let player = harness.player
        await player.playQueue(PlayerHarness.songs("a"), startingAt: 0)
        harness.confirm(progress: 40)
        harness.web.reset()
        player.presentation.openMiniPlayer(mode: mode)
        let controller = MiniPlayerWindowController.makeTestInstance(
            window: MiniPlayerScene.makeWindow(), playerService: player, themes: harness.makeThemes()
        )

        controller.returnToMainWindow()

        #expect(!player.isMiniPlayerVisible)
        #expect(!player.shouldHostPlaybackInMiniPlayer)
        #expect(player.presentation.consumeMiniPlayerMainWindowRestoreRequest())
        #expect(player.isPlaying)
        #expect(player.progress == 40)
        #expect(harness.web.calls.isEmpty)
    }
}
