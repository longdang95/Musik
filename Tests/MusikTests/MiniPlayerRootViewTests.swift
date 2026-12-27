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

    private static func makeServices(player: PlayerService) -> MiniPlayerServices {
        MiniPlayerServices(
            player: player,
            youtubePlayer: YouTubePlayerService(playbackController: MockYouTubeWatchPlaybackController()),
            client: MockYTMusicClient(),
            syncedLyrics: SyncedLyricsService(providers: []),
            auth: AuthService(webKitManager: MockWebKitManager())
        )
    }

    private static func draws(standard: Bool, in host: NSView) async -> Bool {
        await eventually {
            host.layoutSubtreeIfNeeded()
            return Self.contains(WindowDragNSView.self, in: host) == standard
        }
    }

    private static func contains(_ type: (some NSView).Type, in view: NSView) -> Bool {
        view.subviews.contains { $0.isKind(of: type) || Self.contains(type, in: $0) }
    }
}
