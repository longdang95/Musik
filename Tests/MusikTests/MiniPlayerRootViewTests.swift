import AppKit
import SwiftUI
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
        let services = Self.makeServices(player: harness.player)
        services.player.miniPlayerPanel = panel
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 550, height: 500), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: services.player, themes: themes)
        let host = NSHostingView(rootView: controller.rootView(services, links: harness.makeWinamp().actions.app))
        window.contentView = host
        window.orderFrontRegardless()
        defer {
            window.delegate = nil
            window.close()
        }

        #expect(await Self.draws(standard: true, in: host))
        try await themes.select(#require(themes.themes.last))
        #expect(await Self.draws(standard: false, in: host))
        await themes.select(.standard)
        #expect(await Self.draws(standard: true, in: host))
    }

    @Test("The Main Window button closes the mini player and asks for the main window")
    func mainWindowButton() async throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let themes = harness.makeThemes()
        try await themes.select(#require(themes.themes.last))
        let window = Self.makeWindow()
        let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: harness.player, themes: themes)
        let services = Self.makeServices(player: harness.player)
        let host = NSHostingView(rootView: controller.rootView(services, links: harness.makeWinamp().actions.app))
        window.contentView = host
        window.orderFrontRegardless()
        defer { controller.close() }
        #expect(await Self.draws(standard: false, in: host))
        let area = try #require(Self.first(WinampPointerView.self, in: host))

        try Self.click(area, at: NSPoint(x: 506, y: 98))

        #expect(harness.player.presentation.consumeMiniPlayerMainWindowRestoreRequest())
        #expect(!window.isVisible)
    }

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
        let window = Self.makeWindow()
        let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: player, themes: themes)
        let service = SyncedLyricsService(providers: [StubLyricsProvider(["Song": "[00:00.00]One\n[00:05.00]Two"])])
        let services = Self.makeServices(player: player, lyrics: service)
        let host = NSHostingView(rootView: controller.rootView(services, links: harness.makeWinamp().actions.app))
        window.contentView = host
        window.orderFrontRegardless()
        defer { controller.close() }
        #expect(await Self.draws(standard: false, in: host))
        #expect(await eventually { Self.first(WinampPlaylistPointerView.self, in: host)?.playlist?.isShowingLyrics == false })
        #expect(!player.lyricsTimeline.isActive)

        themes.winampLayout.isLyricsOpen = true
        #expect(await eventually { player.lyricsTimeline.isActive && player.currentLyricsLineIndex == 0 })
        let area = try #require(Self.first(WinampPlaylistPointerView.self, in: host))
        #expect(await eventually { area.playlist?.lyrics.lineControls.map(\.control.label) == ["One", "Two"] })

        player.isMiniPlayerMiniaturized = true
        #expect(await eventually { !player.lyricsTimeline.isActive })
        player.isMiniPlayerMiniaturized = false
        #expect(await eventually { player.lyricsTimeline.isActive })

        themes.winampLayout.showList()
        #expect(await eventually { !player.lyricsTimeline.isActive })
    }

    @Test("More opens the default player's song menu under its button, and AirPlay opens its picker at its own")
    func playlistButtons() async throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let services = Self.makeServices(player: harness.player, auth: harness.signIn())
        await harness.player.playQueue(PlayerHarness.songs("a"), startingAt: 0)
        harness.confirm()
        let themes = harness.makeThemes()
        try await themes.select(#require(themes.themes.last))
        themes.winampLayout.isPlaylistOpen = true
        let window = Self.makeWindow()
        let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: harness.player, themes: themes)
        controller.syncWindowState(animated: false)
        let host = NSHostingView(rootView: controller.rootView(services, links: harness.makeWinamp().actions.app))
        window.contentView = host
        window.orderFrontRegardless()
        defer { controller.close() }
        #expect(await Self.draws(standard: false, in: host))
        let area = try #require(Self.first(WinampPlaylistPointerView.self, in: host))
        var opened: (titles: [String], corner: NSPoint)?
        area.popUp = { menu, corner, _ in opened = (menu.items.map(\.title), corner) }

        try Self.click(area, at: NSPoint(x: 224, y: 364))
        let expected = ["Like", "Dislike", "Start Radio", "Add to Library", "Add to Playlist", "Share", "Play Next", "Add to Queue"]
        #expect(opened?.titles.filter(expected.contains) == expected)
        #expect(opened?.corner == NSPoint(x: 202, y: 382))

        try Self.click(area, at: NSPoint(x: 108, y: 364))
        #expect(harness.web.calls.contains(.airPlayPicker))
        #expect(harness.web.airPlayPoint == window.convertPoint(toScreen: area.convert(NSPoint(x: 108, y: 364), to: nil)))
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
            window: Self.makeWindow(), playerService: player, themes: harness.makeThemes()
        )

        controller.returnToMainWindow()

        #expect(!player.isMiniPlayerVisible)
        #expect(!player.shouldHostPlaybackInMiniPlayer)
        #expect(player.presentation.consumeMiniPlayerMainWindowRestoreRequest())
        #expect(player.isPlaying)
        #expect(player.progress == 40)
        #expect(harness.web.calls.isEmpty)
    }

    private static func click(_ area: NSView, at point: NSPoint) throws {
        let event = try #require(NSEvent.mouseEvent(
            with: .leftMouseDown, location: area.convert(point, to: nil), modifierFlags: [], timestamp: 0,
            windowNumber: area.window?.windowNumber ?? 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
        area.mouseDown(with: event)
        area.mouseUp(with: event)
    }

    private static func makeWindow() -> NSWindow {
        let window = MiniPlayerTestWindow(
            contentRect: NSRect(x: 0, y: 0, width: 550, height: 232), styleMask: .titled, backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        return window
    }

    private static func makeServices(
        player: PlayerService, lyrics: SyncedLyricsService = SyncedLyricsService(providers: []),
        auth: AuthService = AuthService(webKitManager: MockWebKitManager())
    ) -> MiniPlayerServices {
        MiniPlayerServices(
            player: player,
            youtubePlayer: YouTubePlayerService(playbackController: MockYouTubeWatchPlaybackController()),
            client: MockYTMusicClient(),
            syncedLyrics: lyrics,
            auth: auth
        )
    }

    private static func draws(standard: Bool, in host: NSView) async -> Bool {
        await eventually {
            host.layoutSubtreeIfNeeded()
            let dragArea = Self.first(WindowDragNSView.self, in: host)
            return standard ? dragArea != nil : dragArea == nil
        }
    }

    private static func first<Kind: NSView>(_ type: Kind.Type, in view: NSView) -> Kind? {
        view as? Kind ?? view.subviews.lazy.compactMap { Self.first(type, in: $0) }.first
    }
}
