import AppKit
import Testing
@testable import Musik

@Suite("Dynamic Island window", .serialized, .tags(.service), .timeLimit(.minutes(1)))
@MainActor
struct DynamicIslandWindowControllerTests {
    private final class Displays {
        var connected: [DynamicIslandDisplay]

        init(_ connected: [DynamicIslandDisplay]) {
            self.connected = connected
        }
    }

    private static let external = DynamicIslandDisplay(
        frame: CGRect(x: 40000, y: 0, width: 3008, height: 1692), menuBarHeight: 25, isBuiltIn: false
    )
    private static let builtIn = DynamicIslandDisplay(
        frame: CGRect(x: 50000, y: 0, width: 1512, height: 982), menuBarHeight: 33, notchWidth: 185, isBuiltIn: true
    )
    private static let verse = "[00:10.00]First line\n[00:30.00]Second line"

    @Test("The island opens above the menu bar of the external display and never takes keyboard focus")
    func opensOnExternalDisplay() throws {
        let player = PlayerService()
        let controller = DynamicIslandWindowController { [Self.builtIn, Self.external] }
        defer { controller.close() }
        Self.show(controller, player)

        let panel = try #require(controller.panel)
        #expect(panel.isVisible)
        #expect(panel.frame == DynamicIslandLayout(display: Self.external).panelFrame)
        #expect(panel.level.rawValue > NSWindow.Level.mainMenu.rawValue)
        #expect(!panel.canBecomeKey)
        #expect(!panel.canBecomeMain)
        #expect(AccessibilityID.isAuxiliaryPlayerWindowIdentifier(panel.identifier?.rawValue))
        #expect(!MainWindowLayout.isPrimaryWindow(panel))
    }

    @Test("The island is allowed over full-screen apps and isn't hidden along with Musik")
    func staysUp() throws {
        let controller = DynamicIslandWindowController { [Self.external] }
        defer { controller.close() }
        Self.show(controller, PlayerService())

        let panel = try #require(controller.panel)
        #expect(panel.collectionBehavior.isSuperset(of: [.canJoinAllSpaces, .fullScreenAuxiliary]))
        #expect(!panel.canHide)
    }

    @Test("Unplugging the external display moves the open island to the built-in display, and plugging it in moves it back")
    func followsDisplayChanges() throws {
        let displays = Displays([Self.builtIn, Self.external])
        let controller = DynamicIslandWindowController { displays.connected }
        defer { controller.close() }
        Self.show(controller, PlayerService())
        let panel = try #require(controller.panel)

        displays.connected = [Self.builtIn]
        Self.postDisplayChange()
        #expect(panel.frame == DynamicIslandLayout(display: Self.builtIn).panelFrame)

        displays.connected = []
        Self.postDisplayChange()
        #expect(panel.frame == DynamicIslandLayout(display: Self.builtIn).panelFrame)

        displays.connected = [Self.builtIn, Self.external]
        Self.postDisplayChange()
        #expect(panel.frame == DynamicIslandLayout(display: Self.external).panelFrame)
        #expect(controller.panel === panel)
    }

    @Test("Hiding the island from its own button clears the player state, and it can be shown again at once")
    func hidesFromItsOwnButton() throws {
        let original = SettingsManager.shared.showDynamicIsland
        defer { SettingsManager.shared.showDynamicIsland = original }
        let player = PlayerService()
        player.isDynamicIslandVisible = true
        let controller = DynamicIslandWindowController { [Self.external] }
        defer { controller.close() }
        Self.show(controller, player)
        let first = try #require(controller.panel)

        controller.closeFromUserAction()
        #expect(!player.isDynamicIslandVisible)
        #expect(!SettingsManager.shared.showDynamicIsland)
        #expect(controller.panel == nil)

        Self.show(controller, player)
        let second = try #require(controller.panel)
        #expect(second !== first)
        #expect(second.isVisible)
    }

    @Test("The open island looks up the song's lyrics and follows them until it closes")
    func followsLyrics() async throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        await harness.player.play(song: Self.song)
        harness.confirm(progress: 11)
        let service = SyncedLyricsService(providers: [StubLyricsProvider(["Song": Self.verse])])
        let controller = DynamicIslandWindowController { [Self.external] }
        defer { controller.close() }

        Self.show(controller, harness.player, lyrics: service)
        let panel = try #require(controller.panel)
        #expect(await eventually { service.sungLine(for: harness.player)?.text == "First line" })
        harness.confirm(progress: 30)
        #expect(service.sungLine(for: harness.player)?.text == "Second line")

        controller.close()
        #expect(await eventually { !harness.player.lyricsTimeline.isActive })
        #expect(!panel.isVisible)
    }

    @Test("Around a notch, where no line fits, the island leaves lyrics alone until it moves to the external display")
    func followsLyricsOnlyWhereTheyFit() async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        await harness.player.play(song: Self.song)
        harness.confirm(progress: 11)
        let provider = StubLyricsProvider(["Song": Self.verse])
        let service = SyncedLyricsService(providers: [provider])
        let displays = Displays([Self.builtIn])
        let controller = DynamicIslandWindowController { displays.connected }
        defer { controller.close() }
        Self.show(controller, harness.player, lyrics: service)
        #expect(await !eventually(timeout: .milliseconds(200)) { !provider.searches.isEmpty })

        displays.connected = [Self.builtIn, Self.external]
        Self.postDisplayChange()
        #expect(await eventually { service.sungLine(for: harness.player)?.text == "First line" })

        displays.connected = [Self.builtIn]
        Self.postDisplayChange()
        #expect(await eventually { !harness.player.lyricsTimeline.isActive })
    }

    @Test("Opening the island asks YouTube for the playing song's counts")
    func requestsCounts() async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        await harness.player.play(song: Self.song)
        let youtube = MockYouTubeClient()
        let controller = DynamicIslandWindowController { [Self.external] }
        defer { controller.close() }
        Self.show(controller, harness.player, youtube: youtube)
        #expect(await eventually { youtube.requestedWatchNextVideoIds == ["a"] })
    }

    @Test("A song opened from a link is looked up once its real title is known")
    func waitsForTitle() async {
        let gate = AsyncGate()
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        harness.client.playback.beforeGetSongReturn = { _ in await gate.wait() }
        await harness.player.play(videoId: "a")
        let provider = StubLyricsProvider(["Mock Song": Self.verse])
        let service = SyncedLyricsService(providers: [provider])
        let controller = DynamicIslandWindowController { [Self.external] }
        defer { controller.close() }
        Self.show(controller, harness.player, lyrics: service)
        #expect(await !eventually(timeout: .milliseconds(200)) { !provider.searches.isEmpty })

        await gate.open()
        #expect(await eventually { harness.player.currentTrack?.title == "Mock Song" })
        harness.confirm(progress: 11)
        #expect(await eventually { service.sungLine(for: harness.player)?.text == "First line" })
    }

    private static let song = Song(id: "a", title: "Song", artists: [], album: nil, duration: 200, thumbnailURL: nil, videoId: "a")

    private static func show(
        _ controller: DynamicIslandWindowController,
        _ player: PlayerService,
        lyrics: SyncedLyricsService = SyncedLyricsService(providers: []),
        youtube: MockYouTubeClient = MockYouTubeClient()
    ) {
        let services = DynamicIslandServices(
            player: player,
            client: MockYTMusicClient(),
            syncedLyrics: lyrics,
            songCounts: SongCountsService(client: youtube),
            auth: AuthService(webKitManager: MockWebKitManager())
        )
        controller.show(services) {
            Issue.record("Nothing here asks for the main window")
        }
    }

    private static func postDisplayChange() {
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: NSApplication.shared)
    }
}
