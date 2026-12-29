import AppKit
import SwiftUI
import Testing
@testable import Musik

@Suite("Winamp sidebar", .serialized, .tags(.service))
@MainActor
struct WinampSidebarTests {
    @Test("The tree has the account, every page, the sections and the pinned playlists")
    func rows() async throws {
        let scene = try await SidebarScene()
        defer { scene.close() }
        #expect(await scene.showsRows(16))

        await scene.click(row: 4)
        #expect(scene.state.route == .item(.explore))
        await scene.click(row: 12)
        #expect(scene.state.route == .item(.history))
        await scene.click(row: 15)
        #expect(scene.state.route == scene.pins.items.last.map(MusicRoute.pinned))
    }

    @Test("Moving and removing pins changes the tree in place")
    func pins() async throws {
        let scene = try await SidebarScene()
        defer { scene.close() }
        #expect(await scene.showsRows(16))
        let (first, last) = try (#require(scene.pins.items.first), #require(scene.pins.items.last))

        scene.pins.moveUp(contentId: last.contentId)
        #expect(await scene.showsRows(16))
        await scene.click(row: 14)
        #expect(scene.state.route == .pinned(last))
        scene.pins.remove(contentId: last.contentId)
        #expect(await scene.showsRows(15))
        await scene.click(row: 14)
        #expect(scene.state.route == .pinned(first))
    }

    @Test("Clicking a section closes and opens it, and the choice is saved")
    func sections() async throws {
        let scene = try await SidebarScene()
        defer { scene.close() }
        #expect(await scene.showsRows(16))

        await scene.click(row: 3)
        #expect(await scene.showsRows(11))
        #expect(SettingsManager.shared.collapsedSidebarSections == [.discover])
        await scene.click(row: 3)
        #expect(await scene.showsRows(16))
    }

    @Test("Without an account the tree leaves out the collection and playlists")
    func signedOut() async throws {
        let scene = try await SidebarScene(isSignedIn: false)
        defer { scene.close() }
        #expect(await scene.showsRows(9))
    }

    @Test("Rows and headers grow with the text size, on top of the system's sidebar size", arguments: [true, false])
    func textSize(isSkinned: Bool) async throws {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        for (rowSize, row) in [(SidebarRowSize.small, isSkinned ? 16.0 : 24), (.medium, isSkinned ? 20 : 28), (.large, isSkinned ? 26 : 34)] {
            SettingsManager.shared.textSizes = TextSizes(songLists: .largest, searchResults: .largest, queueAndLyrics: .largest)
            let scene = try await SidebarScene(isSkinned: isSkinned, rowSize: rowSize)
            defer { scene.close() }
            #expect(await scene.showsRows(16))
            let spacing = scene.height(ofRow: 1) - row
            let header = scene.height(ofRow: 3)
            #expect((0 ... 10).contains(spacing))
            SettingsManager.shared.textSizes.sidebar = .largest
            #expect(await scene.settles { scene.height(ofRow: 1) == row * 1.5 + spacing })
            #expect(await scene.settles { scene.height(ofRow: 3) > header + 4 })
            #expect(await scene.showsRows(16))
        }
    }

    @Test("Default keeps the standard sidebar, with the same rows")
    func stock() async throws {
        let stock = try await SidebarScene(isSkinned: false)
        defer { stock.close() }
        #expect(await stock.showsRows(16))
        #expect(stock.table?.style == .sourceList)
        #expect(!stock.hasScrollBar)

        let skinned = try await SidebarScene()
        defer { skinned.close() }
        #expect(await skinned.showsRows(16))
        #expect(skinned.table?.style == .plain)
        #expect(skinned.hasScrollBar)
    }
}

@Suite("Page summary", .tags(.model))
@MainActor
struct PageSummaryTests {
    @Test("The status row shows the page on top, and the one below after it closes")
    func summary() {
        let summary = PageSummary()
        let (list, artist) = (UUID(), UUID())
        #expect(summary.text == nil)
        summary.show("24 songs", for: list, isRoot: false)
        summary.show("Artist", for: artist, isRoot: false)
        summary.show("25 songs", for: list, isRoot: false)
        #expect(summary.text == "Artist")
        summary.remove(artist)
        #expect(summary.text == "25 songs")
    }

    @Test("A playlist is summed up by its songs and length")
    func playlist() {
        let playlist = TestFixtures.makePlaylist()
        let songs = TestFixtures.makeSongs(count: 2)
        #expect(PlaylistDetail(playlist: playlist, tracks: songs, duration: "7 min").lengthSummary.hasSuffix(", 7 min"))
        let untimed = PlaylistDetail(playlist: playlist, tracks: songs)
        #expect(untimed.lengthSummary == untimed.trackCountDisplay)
    }
}

@MainActor
@Observable
private final class SidebarState {
    var route: MusicRoute? = .item(.home)
}

private struct SidebarHost: View {
    @Bindable var state: SidebarState
    let client: MockYTMusicClient

    var body: some View {
        Sidebar(route: self.$state.route, client: self.client) { self.state.route = $0 }
    }
}

@MainActor
private struct SidebarScene {
    let state = SidebarState()
    let pins = SidebarPinnedItemsManager(fileURL: nil)
    private let harness = PlayerHarness()
    private let collapsed = SettingsManager.shared.collapsedSidebarSections
    private let window: NSWindow
    private let host: NSView

    init(isSignedIn: Bool = true, isSkinned: Bool = true, rowSize: SidebarRowSize = .medium) async throws {
        SettingsManager.shared.collapsedSidebarSections = []
        let client = MockYTMusicClient()
        let auth = AuthService(webKitManager: MockWebKitManager())
        if isSignedIn {
            auth.completeLogin(sapisid: "mock-token")
        }
        for name in ["Morning Mix", "Late Night Drive"] {
            self.pins.add(.from(TestFixtures.makePlaylist(id: "VL-\(name)", title: name)))
        }
        let skin = isSkinned ? try await SkinFixture.bundled() : nil
        let root = SidebarHost(state: self.state, client: client)
            .environment(\.winampSkin, skin)
            .environment(\.sidebarRowSize, rowSize)
            .environment(auth)
            .environment(AccountService(ytMusicClient: client, authService: auth))
            .environment(self.harness.player)
            .environment(self.pins)
            .environment(PodcastsAvailabilityService())
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        self.host = host
        self.window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 220, height: 700), styleMask: .borderless, backing: .buffered, defer: false)
        self.window.isReleasedWhenClosed = false
        self.window.contentView = host
        self.window.orderFrontRegardless()
    }

    var table: NSTableView? {
        Self.first(NSTableView.self, in: self.host)
    }

    var hasScrollBar: Bool {
        let bar = Self.first(WinampScrollBarView.self, in: self.host)
        return bar != nil
    }

    func close() {
        self.window.close()
        self.harness.tearDown()
        SettingsManager.shared.collapsedSidebarSections = self.collapsed
    }

    func height(ofRow row: Int) -> CGFloat {
        self.table?.rect(ofRow: row).height ?? 0
    }

    func settles(_ condition: @escaping @MainActor () -> Bool) async -> Bool {
        await eventually {
            self.host.layoutSubtreeIfNeeded()
            return condition()
        }
    }

    func showsRows(_ count: Int) async -> Bool {
        await eventually {
            self.host.layoutSubtreeIfNeeded()
            return self.table?.numberOfRows == count
        }
    }

    func click(row: Int) async {
        try? await Task.sleep(for: .milliseconds(400))
        self.host.layoutSubtreeIfNeeded()
        guard let table else { return }
        let frame = table.convert(table.rect(ofRow: row), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            guard let event = NSEvent.mouseEvent(
                with: type, location: NSPoint(x: frame.midX, y: frame.midY), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: self.window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            ) else { return }
            self.window.sendEvent(event)
            try? await Task.sleep(for: .milliseconds(60))
        }
    }

    private static func first<Kind: NSView>(_ type: Kind.Type, in view: NSView) -> Kind? {
        view as? Kind ?? view.subviews.lazy.compactMap { self.first(type, in: $0) }.first
    }
}
