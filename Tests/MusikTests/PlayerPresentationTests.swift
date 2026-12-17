import Foundation
import Testing
@testable import Musik

@Suite("Player presentation", .serialized, .tags(.service))
@MainActor
struct PlayerPresentationTests {
    @Test("Closing a mini player opened from the main window asks to restore it once")
    func miniPlayerRestoresMainWindow() {
        let player = PlayerService()
        player.presentation.openMiniPlayer(mode: .switchFromMainWindow)
        #expect(player.isMiniPlayerVisible)

        #expect(player.presentation.toggleMiniPlayer(mode: .switchFromMainWindow))
        #expect(!player.isMiniPlayerVisible)
        #expect(player.presentation.consumeMiniPlayerMainWindowRestoreRequest())
        #expect(!player.presentation.consumeMiniPlayerMainWindowRestoreRequest())

        player.presentation.openMiniPlayer()
        #expect(!player.presentation.closeMiniPlayer())
    }

    @Test("Mini player panel toggles between compact and expanded, leaving lyrics for expanded")
    func panelToggle() {
        let player = PlayerService()
        player.miniPlayerPanel = .lyrics
        player.presentation.toggleMiniPlayerPanel()
        #expect(player.miniPlayerPanel == .expanded)
        player.presentation.toggleMiniPlayerPanel()
        #expect(player.miniPlayerPanel == .compact)
    }

    @Test("Showing or hiding the Dynamic Island saves the choice for the next launch")
    func dynamicIslandChoicePersists() throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let settings = isolated.make()
        let player = PlayerService()

        player.presentation.setDynamicIslandVisible(false, settings: settings)
        #expect(!player.isDynamicIslandVisible)
        #expect(!isolated.make().showDynamicIsland)

        player.presentation.setDynamicIslandVisible(true, settings: settings)
        #expect(player.isDynamicIslandVisible)
        #expect(isolated.make().showDynamicIsland)
    }

    @Test("Clearing playback hides the Dynamic Island but keeps the saved choice")
    func resetKeepsDynamicIslandChoice() {
        let original = SettingsManager.shared.showDynamicIsland
        defer { SettingsManager.shared.showDynamicIsland = original }
        SettingsManager.shared.showDynamicIsland = true
        let player = PlayerService()
        player.isDynamicIslandVisible = true
        player.presentation.reset()
        #expect(!player.isDynamicIslandVisible)
        #expect(SettingsManager.shared.showDynamicIsland)
    }

    @Test("Artist navigation requests are consumed once")
    func artistNavigation() throws {
        let player = PlayerService()
        player.presentation.requestArtistNavigation()
        let request = try #require(player.artistNavigationRequest)
        #expect(!player.presentation.consumeArtistNavigationRequest(UUID()))
        #expect(player.presentation.consumeArtistNavigationRequest(request))
        #expect(player.artistNavigationRequest == nil)
    }

    @Test("A track change closes video mode except right after the video window opens")
    func trackChangeClosesVideo() async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        harness.player.showVideo = true
        harness.player.presentation.videoWindowDidOpen()
        await harness.player.play(song: TestFixtures.makeSong(id: "a"))
        #expect(harness.player.showVideo)

        harness.player.presentation.videoWindowDidClose()
        await harness.player.play(song: TestFixtures.makeSong(id: "b"))
        #expect(!harness.player.showVideo)
    }
}
