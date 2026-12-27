import AppKit
import SwiftUI
import Testing
@testable import Musik

@MainActor
struct MiniPlayerScene {
    let window: NSWindow
    let controller: MiniPlayerWindowController
    let host: NSView

    init(
        _ harness: PlayerHarness, themes: ThemeStore, lyrics: SyncedLyricsService = SyncedLyricsService(providers: []),
        auth: AuthService = AuthService(webKitManager: MockWebKitManager())
    ) {
        let services = MiniPlayerServices(
            player: harness.player,
            youtubePlayer: YouTubePlayerService(playbackController: MockYouTubeWatchPlaybackController()),
            client: MockYTMusicClient(),
            syncedLyrics: lyrics,
            auth: auth
        )
        self.window = Self.makeWindow()
        self.controller = MiniPlayerWindowController.makeTestInstance(window: self.window, playerService: harness.player, themes: themes)
        self.controller.syncWindowState(animated: false)
        self.host = NSHostingView(rootView: self.controller.rootView(services, links: harness.makeWinamp().actions.app))
        self.window.contentView = self.host
        self.window.orderFrontRegardless()
    }

    var lyrics: WinampLyrics? {
        self.first(WinampPlaylistPointerView.self)?.playlist?.lyrics
    }

    func draws(standard: Bool) async -> Bool {
        await eventually {
            self.host.layoutSubtreeIfNeeded()
            let dragArea = self.first(WindowDragNSView.self)
            return standard ? dragArea != nil : dragArea == nil
        }
    }

    func first<Kind: NSView>(_ type: Kind.Type) -> Kind? {
        Self.first(type, in: self.host)
    }

    static func makeWindow() -> NSWindow {
        let window = MiniPlayerTestWindow(
            contentRect: NSRect(x: 0, y: 0, width: 550, height: 232), styleMask: .titled, backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        return window
    }

    static func click(_ area: NSView, at point: NSPoint) throws {
        let event = try #require(NSEvent.mouseEvent(
            with: .leftMouseDown, location: area.convert(point, to: nil), modifierFlags: [], timestamp: 0,
            windowNumber: area.window?.windowNumber ?? 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
        area.mouseDown(with: event)
        area.mouseUp(with: event)
    }

    private static func first<Kind: NSView>(_ type: Kind.Type, in view: NSView) -> Kind? {
        view as? Kind ?? view.subviews.lazy.compactMap { self.first(type, in: $0) }.first
    }
}
