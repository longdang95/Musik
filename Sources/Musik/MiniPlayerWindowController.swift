import AppKit
import SwiftUI

struct MiniPlayerServices {
    let player: PlayerService
    let youtubePlayer: YouTubePlayerService
    let client: any YTMusicClientProtocol
    let syncedLyrics: SyncedLyricsService
    let auth: AuthService
}

@MainActor
final class MiniPlayerWindowController: NSObject, NSWindowDelegate {
    static let shared = MiniPlayerWindowController()
    private static let autosaveName = "MusikMiniPlayerWindow"

    private var window: NSWindow?
    private var hostingView: NSHostingView<AnyView>?
    private weak var playerService: PlayerService?
    private var animationTargetFrame: NSRect?
    private let themes: ThemeStore

    private init(themes: ThemeStore = .shared) {
        self.themes = themes
    }

    static func makeTestInstance(window: NSWindow, playerService: PlayerService, themes: ThemeStore) -> MiniPlayerWindowController {
        let controller = MiniPlayerWindowController(themes: themes)
        controller.attach(window, playerService: playerService)
        return controller
    }

    func rootView(_ services: MiniPlayerServices, links: WinampPlayer.AppLinks) -> AnyView {
        let actions = WinampPlayer.Actions(
            minimize: { [weak self] in self?.miniaturizeFromUserAction() },
            close: { [weak self] in self?.closeFromUserAction() },
            showMainWindow: { [weak self] in self?.returnToMainWindow() },
            app: links
        )
        return AnyView(
            MiniPlayerWindow(client: services.client, themes: self.themes, winampActions: actions)
                .environment(services.player)
                .environment(services.youtubePlayer)
                .environment(WebKitManager.shared)
                .environment(services.auth)
                .environment(FavoritesManager.shared)
                .environment(SongLikeStatusManager.shared)
                .environment(services.syncedLyrics)
        )
    }

    func show(_ services: MiniPlayerServices, links: WinampPlayer.AppLinks) {
        let playerService = services.player
        let rootView = self.rootView(services, links: links)
        if let hostingView {
            hostingView.rootView = rootView
        } else {
            let hostingView = NSHostingView(rootView: rootView)
            hostingView.sizingOptions = []
            hostingView.safeAreaRegions = []
            self.hostingView = hostingView
            self.attach(Self.makeWindow(contentView: hostingView, content: self.content(for: playerService)), playerService: playerService)
        }
        self.playerService = playerService
        playerService.isMiniPlayerMiniaturized = self.window?.isMiniaturized ?? false
        self.syncWindowState(animated: false, keepingOnScreen: self.themes.activeSkin != nil)
        self.window?.orderFront(nil)
    }

    func close() {
        guard let window else { return }
        window.saveFrame(usingName: Self.autosaveName)
        self.detach()
        window.close()
    }

    func closeFromUserAction() {
        _ = self.playerService?.presentation.closeMiniPlayer()
        self.close()
    }

    func returnToMainWindow() {
        _ = self.playerService?.presentation.closeMiniPlayer(restoringMainWindow: true)
        self.close()
    }

    func miniaturizeFromUserAction() {
        self.window?.miniaturize(nil)
    }

    func orderFrontIfVisible() {
        self.window?.orderFrontRegardless()
    }

    func themeDidChange() {
        guard let window, let content = self.playerService.map(self.content), content.size != window.frame.size else { return }
        self.syncWindowState(animated: false, keepingOnScreen: true)
    }

    func syncWindowState(animated: Bool = true, keepingOnScreen: Bool = false) {
        guard let window, let content = self.playerService.map(self.content) else { return }
        window.level = self.themes.settings.keepMiniPlayerOnTop ? .floating : .normal
        let current = self.animationTargetFrame ?? window.frame
        Self.applyStyle(of: content, to: window)
        let frame = Self.frame(for: content, replacing: current, keepingOnScreen: keepingOnScreen)
        guard animated else {
            self.animationTargetFrame = nil
            Self.setFrameImmediately(frame, on: window)
            return
        }
        self.animationTargetFrame = frame
        NSAnimationContext.runAnimationGroup { context in
            context.duration = window.animationResizeTime(frame)
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            window.animator().setFrame(frame, display: true)
        } completionHandler: {
            MainActor.assumeIsolated {
                guard self.animationTargetFrame == frame else { return }
                self.animationTargetFrame = nil
            }
        }
    }

    func windowWillMove(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === self.window, let target = self.animationTargetFrame else { return }
        self.animationTargetFrame = nil
        let current = window.frame
        let rebased = NSRect(x: current.minX, y: current.maxY - target.height, width: target.width, height: target.height)
        Self.setFrameImmediately(rebased, on: window)
    }

    private static func setFrameImmediately(_ frame: NSRect, on window: NSWindow) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0
            window.animator().setFrame(frame, display: true)
        }
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === self.window else { return }
        window.saveFrame(usingName: Self.autosaveName)
        _ = self.playerService?.presentation.closeMiniPlayer()
        self.detach()
    }

    func windowDidMiniaturize(_ notification: Notification) {
        self.setMiniaturized(true, by: notification)
    }

    func windowDidDeminiaturize(_ notification: Notification) {
        self.setMiniaturized(false, by: notification)
    }

    private func setMiniaturized(_ isMiniaturized: Bool, by notification: Notification) {
        guard notification.object as? NSWindow === self.window else { return }
        self.playerService?.isMiniPlayerMiniaturized = isMiniaturized
    }

    private func attach(_ window: NSWindow, playerService: PlayerService) {
        self.window = window
        self.playerService = playerService
        playerService.isMiniPlayerMiniaturized = window.isMiniaturized
        window.delegate = self
    }

    private func detach() {
        self.window?.delegate = nil
        self.playerService?.isMiniPlayerMiniaturized = false
        self.animationTargetFrame = nil
        self.window = nil
        self.hostingView = nil
        self.playerService = nil
    }

    private func content(for player: PlayerService) -> MiniPlayerContent {
        MiniPlayerContent(player: player, themes: self.themes)
    }

    private static func applyStyle(of content: MiniPlayerContent, to window: NSWindow) {
        if window.styleMask != content.styleMask {
            window.styleMask = content.styleMask
            for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                window.standardWindowButton(button)?.isHidden = true
            }
        }
        let limits = content.sizeLimits
        window.contentMinSize = limits.min
        window.contentMaxSize = limits.max
        window.minSize = limits.min
        window.maxSize = limits.max
    }

    private static func frame(for content: MiniPlayerContent, replacing current: NSRect, keepingOnScreen: Bool) -> NSRect {
        var frame = NSRect(origin: NSPoint(x: current.minX, y: current.maxY - content.size.height), size: content.size)
        guard let screen = self.screenArea(under: current) else { return frame }
        if keepingOnScreen || content.isWinamp && content.size != current.size {
            frame.origin.x = max(min(frame.minX, screen.maxX - frame.width), screen.minX)
        }
        if keepingOnScreen {
            frame.origin.y = min(max(frame.minY, screen.minY), screen.maxY - frame.height)
        }
        return frame
    }

    private static func screenArea(under frame: NSRect) -> NSRect? {
        func overlap(_ area: NSRect) -> CGFloat {
            let shared = area.intersection(frame)
            return shared.width * shared.height
        }
        return NSScreen.screens.map(\.visibleFrame).max { overlap($0) < overlap($1) }
    }

    private static func makeWindow(contentView: NSView, content: MiniPlayerContent) -> NSWindow {
        let window = MiniPlayerHostWindow(
            contentRect: NSRect(origin: .zero, size: content.size),
            styleMask: MiniPlayerContent.standard(.compact).styleMask,
            backing: .buffered,
            defer: false
        )
        let containerView = NSView(frame: NSRect(origin: .zero, size: content.size))
        contentView.frame = containerView.bounds
        contentView.autoresizingMask = [.width, .height]
        containerView.addSubview(contentView)
        window.contentView = containerView
        window.isReleasedWhenClosed = false
        window.title = "Mini Player"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.backgroundColor = .clear
        window.isOpaque = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.identifier = NSUserInterfaceItemIdentifier(AccessibilityID.MiniPlayer.container)
        window.setFrameAutosaveName(Self.autosaveName)
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            window.standardWindowButton(button)?.isHidden = true
        }
        if !window.setFrameUsingName(Self.autosaveName), let screen = NSScreen.main?.visibleFrame {
            window.setFrameOrigin(NSPoint(x: screen.maxX - window.frame.width - 32, y: screen.maxY - window.frame.height - 32))
        }
        return window
    }
}
