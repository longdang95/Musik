import AppKit
import Testing
@testable import Musik

@Suite("Mini player playback hosting", .serialized, .tags(.service))
@MainActor
struct MiniPlayerWindowControllerTests {
    @Test("Minimizing and restoring an open mini player transfers playback hosting", arguments: [
        PlayerPresentation.MiniPlayerMode.auxiliary,
        .switchFromMainWindow,
    ])
    func miniaturizationTransfersPlaybackHosting(mode: PlayerPresentation.MiniPlayerMode) throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let themes = ThemeStore(settings: isolated.make())
        let playerService = PlayerService()
        playerService.presentation.openMiniPlayer(mode: mode)
        let window = Self.makeWindow()
        let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: playerService, themes: themes)
        defer { controller.close() }
        #expect(playerService.shouldHostPlaybackInMiniPlayer)

        NotificationCenter.default.post(name: NSWindow.didMiniaturizeNotification, object: window)

        #expect(playerService.isMiniPlayerVisible)
        #expect(playerService.isMiniPlayerMiniaturized)
        #expect(!playerService.shouldHostPlaybackInMiniPlayer)

        let otherWindow = Self.makeWindow()
        defer { otherWindow.close() }
        NotificationCenter.default.post(name: NSWindow.didDeminiaturizeNotification, object: otherWindow)
        #expect(!playerService.shouldHostPlaybackInMiniPlayer)

        NotificationCenter.default.post(name: NSWindow.didDeminiaturizeNotification, object: window)

        #expect(playerService.isMiniPlayerVisible)
        #expect(!playerService.isMiniPlayerMiniaturized)
        #expect(playerService.shouldHostPlaybackInMiniPlayer)

        playerService.showVideo = true
        NotificationCenter.default.post(name: NSWindow.didMiniaturizeNotification, object: window)
        NotificationCenter.default.post(name: NSWindow.didDeminiaturizeNotification, object: window)
        #expect(!playerService.shouldHostPlaybackInMiniPlayer)
    }

    @Test("Closing a minimized window clears its state and ignores late notifications")
    func closingMinimizedWindowClearsState() throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let themes = ThemeStore(settings: isolated.make())
        let playerService = PlayerService()
        playerService.presentation.openMiniPlayer()
        let window = Self.makeWindow()
        let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: playerService, themes: themes)
        defer { controller.close() }
        NotificationCenter.default.post(name: NSWindow.didMiniaturizeNotification, object: window)
        #expect(playerService.isMiniPlayerMiniaturized)

        controller.closeFromUserAction()

        #expect(!playerService.isMiniPlayerVisible)
        #expect(!playerService.isMiniPlayerMiniaturized)
        #expect(!playerService.shouldHostPlaybackInMiniPlayer)

        playerService.presentation.openMiniPlayer()
        NotificationCenter.default.post(name: NSWindow.didMiniaturizeNotification, object: window)
        #expect(!playerService.isMiniPlayerMiniaturized)
        #expect(playerService.shouldHostPlaybackInMiniPlayer)
    }

    @Test("Changing theme resizes the open mini player in place without closing it")
    func themeChangeKeepsMiniPlayerOpen() async throws {
        try await self.withThemes { themes in
            let playerService = PlayerService()
            playerService.presentation.openMiniPlayer(mode: .switchFromMainWindow)
            let window = Self.makeWindow()
            let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: playerService, themes: themes)
            defer { controller.close() }
            let screen = try #require(NSScreen.main?.visibleFrame)
            let origin = NSPoint(x: screen.minX + 40, y: screen.minY + 300)
            window.setFrame(NSRect(origin: origin, size: NSSize(width: 320, height: 184)), display: false)
            let top = window.frame.maxY

            try await themes.select(#require(themes.themes.last))
            controller.themeDidChange()
            #expect(window.frame == NSRect(x: origin.x, y: top - 232, width: 550, height: 232))
            #expect(window.contentMinSize == window.contentMaxSize)
            #expect(playerService.shouldHostPlaybackInMiniPlayer)
            #expect(playerService.shouldRestoreMainWindowWhenMiniPlayerCloses)

            playerService.miniPlayerPanel = .expanded
            controller.syncWindowState(animated: false)
            #expect(window.frame.size == NSSize(width: 550, height: 232))

            await themes.select(.standard)
            controller.themeDidChange()
            #expect(window.frame == NSRect(x: origin.x, y: top - 320, width: 320, height: 320))
            #expect(playerService.isMiniPlayerVisible)
            #expect(playerService.shouldHostPlaybackInMiniPlayer)
        }
    }

    @Test("Changing theme at the edge of the screen keeps the whole player on it")
    func themeChangeStaysOnScreen() async throws {
        try await self.withThemes { themes in
            let playerService = PlayerService()
            playerService.presentation.openMiniPlayer()
            let window = Self.makeWindow()
            let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: playerService, themes: themes)
            defer { controller.close() }
            let screen = try #require(NSScreen.main?.visibleFrame)
            window.setFrame(NSRect(x: screen.maxX - 320, y: screen.minY, width: 320, height: 184), display: false)

            try await themes.select(#require(themes.themes.last))
            controller.themeDidChange()

            #expect(window.frame == NSRect(x: screen.maxX - 550, y: screen.minY, width: 550, height: 232))
        }
    }

    @Test("The Winamp player switches size below a fixed top edge and remembers it")
    func winampSizes() async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let themes = ThemeStore(settings: isolated.make())
        try await themes.select(#require(themes.themes.last))
        let playerService = PlayerService()
        let window = Self.makeWindow()
        let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: playerService, themes: themes)
        defer { controller.close() }
        controller.syncWindowState(animated: false)
        let double = window.frame
        #expect(double.size == NSSize(width: 550, height: 232))

        themes.winampLayout.isDoubleSize = false
        controller.syncWindowState(animated: false)
        #expect(window.frame == NSRect(x: double.minX, y: double.maxY - 116, width: 275, height: 116))
        #expect(window.contentMinSize == window.contentMaxSize)

        let relaunched = ThemeStore(settings: isolated.make())
        #expect(MiniPlayerContent(player: playerService, themes: relaunched).size == NSSize(width: 275, height: 116))

        themes.winampLayout.isDoubleSize = true
        controller.syncWindowState(animated: false)
        #expect(window.frame == double)
    }

    @Test("Opening the playlist extends the Winamp player downwards at both sizes, and is remembered")
    func winampPlaylistSizes() async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let themes = ThemeStore(settings: isolated.make())
        try await themes.select(#require(themes.themes.last))
        let playerService = PlayerService()
        let window = Self.makeWindow()
        let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: playerService, themes: themes)
        defer { controller.close() }
        controller.syncWindowState(animated: false)
        let closed = window.frame
        #expect(closed.size == NSSize(width: 550, height: 232))

        themes.winampLayout.isPlaylistOpen = true
        controller.syncWindowState(animated: false)
        #expect(window.frame == NSRect(x: closed.minX, y: closed.maxY - 638, width: 550, height: 638))

        themes.winampLayout.isDoubleSize = false
        controller.syncWindowState(animated: false)
        #expect(window.frame == NSRect(x: closed.minX, y: closed.maxY - 319, width: 275, height: 319))
        #expect(window.contentMinSize == window.contentMaxSize)

        let relaunched = ThemeStore(settings: isolated.make())
        #expect(MiniPlayerContent(player: playerService, themes: relaunched).size == NSSize(width: 275, height: 319))

        themes.winampLayout.isPlaylistOpen = false
        controller.syncWindowState(animated: false)
        #expect(window.frame == NSRect(x: closed.minX, y: closed.maxY - 116, width: 275, height: 116))
    }

    @Test("Double size and the playlist keep the Winamp player on screen sideways and its top edge in place")
    func layoutChangeStaysOnScreen() async throws {
        try await self.withThemes { themes in
            let playerService = PlayerService()
            let window = Self.makeWindow()
            let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: playerService, themes: themes)
            defer { controller.close() }
            let screen = try #require(NSScreen.main?.visibleFrame)
            themes.winampLayout.isDoubleSize = false
            try await themes.select(#require(themes.themes.last))
            controller.themeDidChange()
            let top = screen.minY + 300
            window.setFrame(NSRect(x: screen.maxX - 275, y: top - 116, width: 275, height: 116), display: false)

            themes.winampLayout.isDoubleSize = true
            controller.syncWindowState(animated: false)
            #expect(window.frame == NSRect(x: screen.maxX - 550, y: top - 232, width: 550, height: 232))

            window.setFrameOrigin(NSPoint(x: screen.minX - 100, y: top - 232))
            themes.settings.keepMiniPlayerOnTop = true
            controller.syncWindowState(animated: false)
            #expect(window.frame.minX == screen.minX - 100)
            themes.winampLayout.isPlaylistOpen = true
            controller.syncWindowState(animated: false)
            #expect(window.frame == NSRect(x: screen.minX, y: top - 638, width: 550, height: 638))
        }
    }

    @Test("Switching between Default and a skin with the playlist open keeps the playlist and the top edge")
    func themeChangeWithPlaylist() async throws {
        try await self.withThemes { themes in
            let playerService = PlayerService()
            let window = Self.makeWindow()
            let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: playerService, themes: themes)
            defer { controller.close() }
            let screen = try #require(NSScreen.main?.visibleFrame)
            themes.winampLayout = WinampLayout(isDoubleSize: false, isPlaylistOpen: true)
            let origin = NSPoint(x: screen.minX + 40, y: screen.minY + 300)
            window.setFrame(NSRect(origin: origin, size: NSSize(width: 320, height: 184)), display: false)
            let top = window.frame.maxY
            let withPlaylist = NSRect(x: origin.x, y: top - 319, width: 275, height: 319)

            try await themes.select(#require(themes.themes.last))
            controller.themeDidChange()
            #expect(window.frame == withPlaylist)
            await themes.select(.standard)
            controller.themeDidChange()
            #expect(window.frame == NSRect(x: origin.x, y: top - 184, width: 320, height: 184))
            try await themes.select(#require(themes.themes.last))
            controller.themeDidChange()
            #expect(window.frame == withPlaylist)
        }
    }

    @Test("Removing the active skin returns the open mini player to Default")
    func removingActiveSkin() async throws {
        try await self.withThemes { themes in
            let playerService = PlayerService()
            playerService.presentation.openMiniPlayer()
            let window = Self.makeWindow()
            let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: playerService, themes: themes)
            defer { controller.close() }
            let main = SkinFixture.bitmap(width: 275, height: 116, color: SkinColor(0xFF0000))
            let file = try SkinFixture.write([("main.bmp", main)])
            defer { try? FileManager.default.removeItem(at: file) }
            let added = try await themes.add(file)
            await themes.select(added)
            controller.themeDidChange()
            #expect(window.frame.size == NSSize(width: 550, height: 232))

            try themes.remove(added)
            controller.themeDidChange()
            #expect(window.frame.size == NSSize(width: 320, height: 184))
            #expect(window.styleMask.contains(.titled))
            #expect(playerService.isMiniPlayerVisible)
            #expect(playerService.shouldHostPlaybackInMiniPlayer)
        }
    }

    @Test("Keep on top applies to the Winamp player")
    func winampPlayerStaysOnTop() async throws {
        try await self.withThemes { themes in
            let playerService = PlayerService()
            let window = Self.makeWindow()
            let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: playerService, themes: themes)
            defer { controller.close() }
            try await themes.select(#require(themes.themes.last))

            themes.settings.keepMiniPlayerOnTop = true
            controller.syncWindowState(animated: false)
            #expect(window.level == .floating)
            themes.settings.keepMiniPlayerOnTop = false
            controller.syncWindowState(animated: false)
            #expect(window.level == .normal)
        }
    }

    private func withThemes(_ body: (ThemeStore) async throws -> Void) async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        try await body(ThemeStore(settings: isolated.make()))
    }

    private static func makeWindow() -> NSWindow {
        let window = MiniPlayerTestWindow(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 184),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        return window
    }
}

@MainActor
private final class MiniPlayerTestWindow: NSWindow {
    override func saveFrame(usingName _: NSWindow.FrameAutosaveName) {}
}
