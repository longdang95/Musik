import AppKit
import SwiftUI
@testable import Musik

@MainActor
struct AppWindowScene {
    final class Window: NSWindow {
        private(set) var zooms = 0
        private(set) var drags = 0

        override func zoom(_: Any?) {
            self.zooms += 1
        }

        override func performDrag(with _: NSEvent) {
            self.drags += 1
        }
    }

    private static var closedHosts: [NSView] = []

    let client = MockYTMusicClient()
    let youtube = MockYouTubeClient()
    let web = FakeMusicWebPlayer()
    let services: AppServices
    let model: MainWindowModel
    let window: Window
    let app = AppDelegate()
    private let host: NSView
    private let shown = PageScene.Path()
    private let previousPlayer = PlayerService.shared
    private let previousVideoPlayer = YouTubePlayerService.shared
    private let previousSource = SettingsManager.shared.appSource
    private let previousLyrics = ThemeStore.shared.mainWindowShowsLyrics
    private let previousAccount = UserDefaults.standard.string(forKey: "selectedBrandId")
    private let previousDefaults = UserDefaults(suiteName: "AppWindowScene")

    static func run(
        theme: String? = "Winamp Classic", isSignedIn: Bool = true, resolvesAccount: Bool = true,
        prepare: (MockYTMusicClient) -> Void = { _ = $0 }, _ body: (AppWindowScene) async throws -> Void
    ) async rethrows {
        let scene = await AppWindowScene(theme: theme, isSignedIn: isSignedIn, resolvesAccount: resolvesAccount, prepare: prepare)
        do {
            try await body(scene)
            await scene.close()
        } catch {
            await scene.close()
            throw error
        }
    }

    private init(theme: String?, isSignedIn: Bool, resolvesAccount: Bool, prepare: (MockYTMusicClient) -> Void) async {
        SettingsManager.shared.appSource = .music
        await Self.select(theme)
        prepare(self.client)
        UserDefaults.standard.removeObject(forKey: "selectedBrandId")
        self.services = AppServices(mocks: AppServices.Mocks(client: self.client, youtubeClient: self.youtube))
        self.services.player.webPlayer = self.web
        self.services.player.transport.nativeQuality = { nil }
        if let previousDefaults {
            self.services.player.queuePersistenceDefaults = previousDefaults
        }
        self.services.player.shuffleMode = .off
        self.services.player.repeatMode = .off
        self.model = MainWindowModel(services: self.services)
        self.model.isStartupComplete = true
        self.model.musicRoute = .item(.home)
        if isSignedIn {
            if resolvesAccount, self.client.accountsListResponse.accounts.isEmpty {
                self.client.accountsListResponse = AccountsListResponse(googleEmail: nil, accounts: [MockUserAccountData.primaryAccount])
            }
            self.services.auth.completeLogin(sapisid: "REDACTED")
            if resolvesAccount {
                await self.services.accounts.fetchAccounts()
            }
        }
        self.window = Window(
            contentRect: NSRect(x: 0, y: 0, width: 1180, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false
        )
        self.window.isReleasedWhenClosed = false
        self.app.mainWindowStyle = self.model.windowStyle
        self.window.delegate = self.app
        let root = AppWindowRoot(shown: self.shown, content: MainWindow(model: self.model).inject(self.services))
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        self.host = host
        self.window.contentView = host
        self.model.windowStyle.attach(self.window)
        self.window.orderFrontRegardless()
        Self.enableAccessibility()
    }

    private static func enableAccessibility() {
        NSApplication.shared.perform(
            NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: NSNumber(value: true), with: "AXEnhancedUserInterface" as NSString
        )
    }

    var player: PlayerService {
        self.services.player
    }

    static func select(_ name: String?) async {
        let themes = ThemeStore.shared
        await themes.select(themes.themes.first { $0.name == name } ?? .standard)
    }

    private func close() async {
        self.shown.isShown = false
        self.host.layoutSubtreeIfNeeded()
        Self.closedHosts.append(self.host)
        self.window.delegate = nil
        self.window.close()
        self.player.transport.stop()
        self.player.session.clearSaved()
        self.services.scrobbling.stopMonitoring()
        PlayerService.shared = self.previousPlayer
        YouTubePlayerService.shared = self.previousVideoPlayer
        SettingsManager.shared.appSource = self.previousSource
        ThemeStore.shared.mainWindowShowsLyrics = self.previousLyrics
        UserDefaults.standard.set(self.previousAccount, forKey: "selectedBrandId")
        await Self.select(nil)
        SongLikeStatusManager.shared.clearCache()
        UserDefaults.standard.removePersistentDomain(forName: "AppWindowScene")
    }

    func settles(timeout: Duration = .seconds(3), _ condition: @escaping @MainActor () -> Bool) async -> Bool {
        await eventually(timeout: timeout) {
            self.host.layoutSubtreeIfNeeded()
            return condition()
        }
    }

    func showAfterLookup(_ lyrics: SyncedLyrics) async {
        _ = await self.settles(timeout: .seconds(5)) { self.services.syncedLyrics.isLoading }
        _ = await self.settles(timeout: .seconds(30)) { !self.services.syncedLyrics.isLoading }
        await self.draws()
        self.services.syncedLyrics.currentLyrics = .synced(lyrics)
    }

    func reattachContent() {
        self.window.contentView = NSView()
        self.window.contentView = self.host
    }

    func draws() async {
        try? await Task.sleep(for: .milliseconds(100))
    }

    func play(_ ids: String...) async {
        await self.player.playQueue(ids.map { TestFixtures.makeSong(id: $0, duration: 200) }, startingAt: 0)
        self.confirm()
    }

    func confirm(duration: Double = 200) {
        guard let load = self.player.binding.load else { return }
        let body: [String: JSON] = [
            "type": "STATE_UPDATE", "token": .string(load.token), "videoId": .string(load.videoId), "isAd": .bool(false),
            "isPlaying": .bool(true), "progress": .number(10), "duration": .number(duration), "hasReadyMedia": .bool(true),
        ]
        MusicBridgeEvent(.object(body)).map(self.player.webSync.handle)
    }

    var elements: [PageElement] {
        PageElement(object: self.host).descendants
    }

    func element(_ label: String) -> PageElement? {
        self.elements.first { $0.label == label }
    }

    func button(_ label: String) -> PageElement? {
        self.elements.first { $0.role == NSAccessibility.Role.button.rawValue && $0.label == label }
    }

    func views<Kind: NSView>(_ type: Kind.Type) -> [Kind] {
        Self.views(type, in: self.host)
    }

    func first<Kind: NSView>(_ type: Kind.Type) -> Kind? {
        self.views(type).first
    }

    var pageSummary: String? {
        self.elements.first { $0.identifier == AccessibilityID.MainWindow.pageSummary }?.label
    }

    var hasPlayerBar: Bool {
        self.elements.contains { $0.identifier == AccessibilityID.PlayerBar.playPauseButton }
    }

    func hasText(_ text: String) -> Bool {
        self.elements.contains { $0.label.contains(text) }
    }

    func isEnabled(_ label: String) -> Bool {
        self.elements.contains { $0.label == label && $0.isEnabled }
    }

    func isDisabled(_ label: String) -> Bool {
        self.elements.contains { $0.label == label && !$0.isEnabled }
    }

    func shows(_ type: (some NSView).Type) -> Bool {
        !self.views(type).isEmpty
    }

    func playlistArea() async -> WinampPlaylistPointerView? {
        _ = await self.settles { self.first(WinampPlaylistPointerView.self)?.playlist?.layout.lowerHeight == 644 }
        return self.first(WinampPlaylistPointerView.self)
    }

    var isSearching: Bool {
        self.window.firstResponder is NSText
    }

    func selectInitialFocus() {
        self.window.perform(NSSelectorFromString("_setUpFirstResponder"))
    }

    func openedMenu(fromButton id: String, in area: WinampPlaylistPointerView) -> NSMenu? {
        let frame = area.playlist?.controls.first { $0.id == id }?.frame ?? .zero
        return self.openedMenu(from: area, at: CGPoint(x: frame.midX, y: frame.midY))
    }

    func openedMenu(from view: WinampPointerView, at point: CGPoint) -> NSMenu? {
        var opened: NSMenu?
        let popUp = view.popUp
        view.popUp = { menu, _, _ in opened = menu }
        self.click(skinPoint: point, in: view)
        view.popUp = popUp
        opened?.update()
        return opened
    }

    func rowMenu(_ row: Int, in area: WinampPlaylistPointerView) -> NSMenu? {
        let list = area.playlist?.layout.listFrame ?? .zero
        let height = area.playlist?.metrics.rowHeight ?? 0
        let point = NSPoint(x: 100 * area.scale, y: (list.minY + (CGFloat(row) + 0.5) * height) * area.scale)
        return self.contextMenu(of: area, at: area.convert(point, to: nil))
    }

    func contextMenu(at element: PageElement) -> NSMenu? {
        let point = self.window.convertPoint(fromScreen: NSPoint(x: element.frame.midX, y: element.frame.midY))
        let menu = self.contextMenu(of: self.host, at: point)
        menu?.update()
        return menu
    }

    func contextMenu(of view: NSView, at point: NSPoint) -> NSMenu? {
        NSEvent.mouseEvent(
            with: .rightMouseDown, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: self.window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ).flatMap(view.menu)
    }

    func click(_ element: PageElement) {
        self.click(at: self.window.convertPoint(fromScreen: NSPoint(x: element.frame.midX, y: element.frame.midY)))
    }

    func click(skinPoint point: CGPoint, in view: WinampPointerView, count: Int = 1) {
        for click in 1 ... count {
            self.click(at: view.convert(NSPoint(x: point.x * view.scale, y: point.y * view.scale), to: nil), count: click)
        }
    }

    func press(at point: NSPoint) {
        if let button = self.host.hitTest(point) as? NSButton {
            button.performClick(nil)
        } else {
            self.click(at: point)
        }
    }

    private func click(at point: NSPoint, count: Int = 1) {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: self.window.windowNumber, context: nil, eventNumber: 0, clickCount: count, pressure: 1
            ).map(self.window.sendEvent)
        }
    }

    private static func views<Kind: NSView>(_ type: Kind.Type, in view: NSView) -> [Kind] {
        (view as? Kind).map { [$0] } ?? view.subviews.flatMap { self.views(type, in: $0) }
    }
}

private struct AppWindowRoot<Content: View>: View {
    let shown: PageScene.Path
    let content: Content

    var body: some View {
        if self.shown.isShown {
            self.content
        }
    }
}

extension AppWindowScene: CustomReflectable {
    nonisolated var customMirror: Mirror {
        Mirror(self, children: [])
    }
}

extension NSMenu {
    var titles: [String] {
        self.items.filter { !$0.isSeparatorItem }.map(\.title)
    }

    var enabledTitles: [String] {
        self.items.filter { !$0.isSeparatorItem && $0.isEnabled }.map(\.title)
    }

    func choose(_ title: String) {
        self.performActionForItem(at: self.indexOfItem(withTitle: title))
    }
}
