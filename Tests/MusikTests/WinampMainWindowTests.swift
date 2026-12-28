import AppKit
import SwiftUI
import Testing
@testable import Musik

@Suite("Winamp main window", .serialized, .tags(.service))
@MainActor
struct WinampMainWindowTests {
    private static let double = CGPoint(x: 14, y: 51)
    private static let lyrics = CGPoint(x: 230, y: 49)
    private static let window = CGPoint(x: 253, y: 49)
    private static let playlist = CGPoint(x: 253, y: 64)
    private static let closeLower = CGPoint(x: 268, y: 7)

    @Test("The main window keeps its own list or lyrics choice, and PL and Lyrics never close the lower half")
    func ownChoice() throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let themes = ThemeStore(settings: isolated.make())
        let main = harness.makeWinamp(themes: themes, place: .mainWindow)
        let miniLayout = themes.winampLayout
        #expect(main.layout.isShowingList)

        self.click(main, Self.lyrics)
        #expect(main.layout.isLyricsOpen)
        #expect(themes.winampLayout == miniLayout)
        #expect(ThemeStore(settings: isolated.make()).mainWindowShowsLyrics)

        self.click(main, Self.lyrics)
        #expect(main.layout.isShowingList)
        self.click(main, Self.playlist)
        #expect(main.layout.isShowingList)

        let mini = harness.makeWinamp(themes: themes)
        self.click(mini, Self.lyrics)
        #expect(mini.layout.isLyricsOpen)
        #expect(!main.layout.isLyricsOpen)
    }

    @Test("Lyrics can be closed back to the list, and the list has no close button")
    func lowerCloseButton() {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let main = harness.makeWinamp(place: .mainWindow)
        let playlist = WinampPlaylist(main)
        #expect(playlist.press(at: Self.closeLower) == .windowDrag)
        #expect(!playlist.controls.contains { $0.control.label == "Hide Queue" })

        self.click(main, Self.lyrics)
        self.click(playlist, Self.closeLower)
        #expect(main.layout.isShowingList)
    }

    @Test("Its window buttons act on the main window, and Double Size is unavailable")
    func windowButtons() {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        var actions: [String] = []
        let main = harness.makeWinamp(place: .mainWindow) { actions.append($0) }

        self.click(main, CGPoint(x: 248, y: 7))
        self.click(main, CGPoint(x: 268, y: 7))
        self.click(main, Self.window)
        #expect(actions == ["minimize", "close", "switch window"])
        #expect(main.press(at: Self.double) == .nothing)
        #expect(main.layout.scale == 1)
        let labels = main.controls.map(\.control.label)
        #expect(labels.contains("Switch to Mini Player"))
        #expect(!labels.contains("Return to Musicc") && !labels.contains("Double Size"))

        let mini = harness.makeWinamp().controls.map(\.control.label)
        #expect(mini.contains("Return to Musicc") && mini.contains("Double Size"))
    }

    @Test("A taller lower half lists more songs and moves its bottom buttons down")
    func height() async throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        await harness.player.playQueue(TestFixtures.makeSongs(count: 100), startingAt: 0)
        harness.confirm()
        let main = harness.makeWinamp(place: .mainWindow)
        let playlist = WinampPlaylist(main)
        let small = playlist.bottomControls.map(\.frame)
        #expect(playlist.rows.count == 11)

        main.mainWindowLowerHeight = 644
        #expect(playlist.rows.count == 45)
        #expect(playlist.bottomControls.map(\.frame) == small.map { $0.offsetBy(dx: 0, dy: 441) })
        #expect(playlist.sprites.map(\.frame.maxY).max() == 644)

        let handle = try #require(playlist.controls.first)
        #expect(handle.frame.height == 586)
        playlist.press(at: CGPoint(x: 264, y: 22))
        playlist.drag(to: CGPoint(x: 264, y: 2000))
        playlist.release(at: CGPoint(x: 264, y: 2000))
        #expect(playlist.rows.last?.index == 99)
        #expect(playlist.sprites.contains { $0.source.origin == CGPoint(x: 52, y: 53) && $0.frame.maxY == 606 })
    }

    @Test("The window shows the player, a lower half that fills the height, and the library beside them")
    func layout() async throws {
        let scene = try await MainWindowScene()
        defer { scene.close() }

        #expect(await scene.settles { scene.frame(of: WinampPlaylistPointerView.self)?.height == 644 })
        #expect(scene.frame(of: WinampPlaylistPointerView.self)?.origin == CGPoint(x: 0, y: 116))
        #expect(scene.library.frame == CGRect(x: 286, y: 20, width: 886, height: 726))

        scene.window.setContentSize(NSSize(width: 980, height: 652))
        #expect(await scene.settles { scene.frame(of: WinampPlaylistPointerView.self)?.height == 536 })
        #expect(await scene.settles { scene.library.frame.size == CGSize(width: 686, height: 618) })
        scene.themes.mainWindowShowsLyrics = true
        #expect(await scene.settles { scene.first(WinampPlaylistPointerView.self)?.playlist?.isShowingLyrics == true })
        #expect(scene.frame(of: WinampPlaylistPointerView.self)?.height == 536)
    }

    @Test("The buttons under a taller list and lyrics are where they are drawn")
    func clicksInWindow() async throws {
        let scene = try await MainWindowScene()
        defer { scene.close() }
        #expect(await scene.settles { scene.frame(of: WinampPlaylistPointerView.self)?.height == 644 })
        scene.themes.mainWindowShowsLyrics = true
        let area = try #require(scene.first(WinampPlaylistPointerView.self))

        try MiniPlayerScene.click(area, at: NSPoint(x: 242, y: 173 + 441 + 9))
        #expect(!scene.themes.mainWindowShowsLyrics)
    }

    private func click(_ model: some WinampPointerModel, _ point: CGPoint) {
        model.press(at: point, clickCount: 1)
        model.release(at: point)
    }
}

@MainActor
private struct MainWindowScene {
    @MainActor
    final class Library {
        var frame = CGRect.zero
    }

    let harness = PlayerHarness()
    let themes: ThemeStore
    let library = Library()
    let window: NSWindow
    private let host: NSView

    init() async throws {
        let themes = self.harness.makeThemes()
        try await themes.select(#require(themes.themes.last))
        let skin = try #require(themes.activeSkin)
        let library = self.library
        self.themes = themes
        let lyrics = SyncedLyricsService(providers: [])
        let winamp = self.harness.makeWinamp(themes: themes, lyrics: lyrics, place: .mainWindow)
        let root = WinampMainWindow(skin: skin, winamp: winamp) {
            Color.clear.onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }, action: { library.frame = $0 })
        }
        .environment(self.harness.player)
        .environment(lyrics)
        self.window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1180, height: 760), styleMask: SkinWindowStyle.skinnedMask, backing: .buffered, defer: false
        )
        self.window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        self.host = host
        self.window.contentView = host
        self.window.orderFrontRegardless()
    }

    func close() {
        self.window.close()
        self.harness.tearDown()
    }

    func settles(_ condition: @escaping @MainActor () -> Bool) async -> Bool {
        await eventually {
            self.host.layoutSubtreeIfNeeded()
            return condition()
        }
    }

    func first<Kind: NSView>(_ type: Kind.Type) -> Kind? {
        Self.first(type, in: self.host)
    }

    func frame(of type: (some NSView).Type) -> CGRect? {
        self.first(type).map { $0.convert($0.bounds, to: self.host) }
    }

    private static func first<Kind: NSView>(_ type: Kind.Type, in view: NSView) -> Kind? {
        view as? Kind ?? view.subviews.lazy.compactMap { self.first(type, in: $0) }.first
    }
}
