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
    func miniaturizationTransfersPlaybackHosting(mode: PlayerPresentation.MiniPlayerMode) {
        let playerService = PlayerService()
        playerService.presentation.openMiniPlayer(mode: mode)
        let window = Self.makeWindow()
        let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: playerService)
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
    func closingMinimizedWindowClearsState() {
        let playerService = PlayerService()
        playerService.presentation.openMiniPlayer()
        let window = Self.makeWindow()
        let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: playerService)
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
    func themeChangeKeepsMiniPlayerOpen() throws {
        try self.withThemes { themes in
            let playerService = PlayerService()
            playerService.presentation.openMiniPlayer(mode: .switchFromMainWindow)
            let window = Self.makeWindow()
            let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: playerService, themes: themes)
            defer { controller.close() }
            let screen = try #require(NSScreen.main?.visibleFrame)
            let origin = NSPoint(x: screen.minX + 40, y: screen.minY + 300)
            window.setFrame(NSRect(origin: origin, size: NSSize(width: 320, height: 184)), display: false)
            let top = window.frame.maxY

            themes.selected = try #require(themes.themes.last)
            controller.themeDidChange()
            #expect(window.frame == NSRect(x: origin.x, y: top - 232, width: 550, height: 232))
            #expect(window.contentMinSize == window.contentMaxSize)
            #expect(playerService.shouldHostPlaybackInMiniPlayer)
            #expect(playerService.shouldRestoreMainWindowWhenMiniPlayerCloses)

            playerService.miniPlayerPanel = .expanded
            controller.syncWindowState(animated: false)
            #expect(window.frame.size == NSSize(width: 550, height: 232))

            themes.selected = .standard
            controller.themeDidChange()
            #expect(window.frame == NSRect(x: origin.x, y: top - 320, width: 320, height: 320))
            #expect(playerService.isMiniPlayerVisible)
            #expect(playerService.shouldHostPlaybackInMiniPlayer)
        }
    }

    @Test("Changing theme at the edge of the screen keeps the whole player on it")
    func themeChangeStaysOnScreen() throws {
        try self.withThemes { themes in
            let playerService = PlayerService()
            playerService.presentation.openMiniPlayer()
            let window = Self.makeWindow()
            let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: playerService, themes: themes)
            defer { controller.close() }
            let screen = try #require(NSScreen.main?.visibleFrame)
            window.setFrame(NSRect(x: screen.maxX - 320, y: screen.minY, width: 320, height: 184), display: false)

            themes.selected = try #require(themes.themes.last)
            controller.themeDidChange()

            #expect(window.frame == NSRect(x: screen.maxX - 550, y: screen.minY, width: 550, height: 232))
        }
    }

    @Test("The Winamp player switches size below a fixed top edge and remembers it")
    func winampSizes() throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let themes = ThemeStore(settings: isolated.make())
        themes.selected = try #require(themes.themes.last)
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
    func winampPlaylistSizes() throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let themes = ThemeStore(settings: isolated.make())
        themes.selected = try #require(themes.themes.last)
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

    @Test("Keep on top applies to the Winamp player")
    func winampPlayerStaysOnTop() throws {
        let original = SettingsManager.shared.keepMiniPlayerOnTop
        defer { SettingsManager.shared.keepMiniPlayerOnTop = original }
        try self.withThemes { themes in
            let playerService = PlayerService()
            let window = Self.makeWindow()
            let controller = MiniPlayerWindowController.makeTestInstance(window: window, playerService: playerService, themes: themes)
            defer { controller.close() }
            themes.selected = try #require(themes.themes.last)

            SettingsManager.shared.keepMiniPlayerOnTop = true
            controller.syncWindowState(animated: false)
            #expect(window.level == .floating)
            SettingsManager.shared.keepMiniPlayerOnTop = false
            controller.syncWindowState(animated: false)
            #expect(window.level == .normal)
        }
    }

    private func withThemes(_ body: (ThemeStore) throws -> Void) throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        try body(ThemeStore(settings: isolated.make()))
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
