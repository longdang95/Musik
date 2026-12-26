import AppKit
import SwiftUI

struct DynamicIslandServices {
    let player: PlayerService
    let client: any YTMusicClientProtocol
    let syncedLyrics: SyncedLyricsService
    let songCounts: SongCountsService
    let auth: AuthService
}

@MainActor
final class DynamicIslandWindowController {
    static let shared = DynamicIslandWindowController { NSScreen.screens.map { DynamicIslandDisplay(screen: $0) } }

    private let displays: () -> [DynamicIslandDisplay]
    private(set) var panel: NSPanel?
    private weak var playerService: PlayerService?
    private var applyLayout: ((DynamicIslandLayout) -> Void)?
    private var displayObserver: NSObjectProtocol?

    init(displays: @escaping () -> [DynamicIslandDisplay]) {
        self.displays = displays
    }

    func show(_ services: DynamicIslandServices, showMainWindow: @escaping () -> Void) {
        guard self.panel == nil, let layout = self.preferredLayout else { return }
        func content(_ layout: DynamicIslandLayout) -> some View {
            DynamicIslandView(layout: layout, client: services.client, showMainWindow: showMainWindow)
                .environment(services.player)
                .environment(services.syncedLyrics)
                .environment(services.songCounts)
                .environment(services.auth)
        }
        let hostingView = FirstMouseHostingView(rootView: content(layout))
        hostingView.sizingOptions = []
        hostingView.safeAreaRegions = []
        let panel = Self.makePanel(contentView: hostingView, frame: layout.panelFrame)
        self.panel = panel
        self.playerService = services.player
        self.applyLayout = { layout in
            hostingView.rootView = content(layout)
            panel.setFrame(layout.panelFrame, display: true)
        }
        self.displayObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let layout = self.preferredLayout else { return }
                self.applyLayout?(layout)
            }
        }
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            panel.animator().alphaValue = 1
        }
    }

    func close() {
        guard let panel else { return }
        self.displayObserver.map(NotificationCenter.default.removeObserver)
        self.displayObserver = nil
        self.applyLayout = nil
        self.panel = nil
        self.playerService = nil
        panel.ignoresMouseEvents = true
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            panel.animator().alphaValue = 0
        } completionHandler: {
            MainActor.assumeIsolated {
                panel.contentView = nil
                panel.close()
            }
        }
    }

    func closeFromUserAction() {
        self.playerService?.presentation.setDynamicIslandVisible(false)
        self.close()
    }

    private var preferredLayout: DynamicIslandLayout? {
        DynamicIslandDisplay.preferred(in: self.displays()).map(DynamicIslandLayout.init)
    }

    private static func makePanel(contentView: NSView, frame: NSRect) -> NSPanel {
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.contentView = contentView
        panel.identifier = NSUserInterfaceItemIdentifier(AccessibilityID.DynamicIsland.container)
        panel.title = String(localized: "Dynamic Island")
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.canHide = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.allowsToolTipsWhenApplicationIsInactive = true
        panel.isExcludedFromWindowsMenu = true
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        return panel
    }
}

@MainActor
extension DynamicIslandDisplay {
    init(screen: NSScreen) {
        let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
        let besideNotch = [screen.auxiliaryTopLeftArea, screen.auxiliaryTopRightArea].compactMap(\.?.width)
        self.init(
            frame: screen.frame,
            menuBarHeight: max(screen.frame.maxY - screen.visibleFrame.maxY, screen.safeAreaInsets.top),
            notchWidth: besideNotch.count == 2 ? screen.frame.width - besideNotch.reduce(0, +) : 0,
            isBuiltIn: id.map { CGDisplayIsBuiltin($0) != 0 } ?? false
        )
    }
}
