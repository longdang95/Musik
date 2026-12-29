import AppKit
import SwiftUI
@testable import Musik

@MainActor
struct PageScene {
    @MainActor
    @Observable
    final class Path {
        var value = NavigationPath()
        var isShown = true
    }

    private static var closedHosts: [NSView] = []
    static let narrowWidth: CGFloat = 520

    let harness = PlayerHarness()
    let auth: AuthService
    let window: NSWindow
    let path = Path()
    private let host: NSView

    init(
        skin: WinampSkin?, width: CGFloat = Self.narrowWidth, height: CGFloat = 600, direction: LayoutDirection = .leftToRight,
        page: (PlayerHarness, Binding<NavigationPath>) -> some View
    ) {
        self.auth = self.harness.signIn()
        let content = page(self.harness, Binding { [path = self.path] in path.value } set: { [path = self.path] in path.value = $0 })
        let root = PageRoot(path: self.path, content: content)
            .environment(\.winampSkin, skin)
            .environment(\.deepColorTheme, skin.map { DeepColorTheme(skin: $0, colorScheme: $0.colorScheme) })
            .environment(\.layoutDirection, direction)
            .environment(self.harness.player)
            .environment(self.auth)
            .environment(SongLikeStatusManager.shared)
            .environment(FavoritesManager.shared)
        self.window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: .borderless, backing: .buffered, defer: false)
        self.window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        self.host = host
        self.window.contentView = host
        self.window.orderFrontRegardless()
        NSApplication.shared.perform(
            NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: NSNumber(value: true), with: "AXEnhancedUserInterface" as NSString
        )
    }

    func close() {
        self.path.isShown = false
        self.host.layoutSubtreeIfNeeded()
        Self.closedHosts.append(self.host)
        self.window.close()
        self.harness.tearDown()
    }

    func settles(_ condition: @escaping @MainActor () -> Bool) async -> Bool {
        await eventually {
            self.host.layoutSubtreeIfNeeded()
            return condition()
        }
    }

    func image() -> CGImage? {
        let bounds = self.host.bounds
        let bitmap = self.host.bitmapImageRepForCachingDisplay(in: bounds)
        bitmap.map { self.host.cacheDisplay(in: bounds, to: $0) }
        return bitmap?.cgImage
    }

    var elements: [PageElement] {
        PageElement(object: self.host).descendants
    }

    func element(_ label: String) -> PageElement? {
        self.elements.first { $0.label == label }
    }

    func button(containing text: String) -> PageElement? {
        self.elements.first { $0.role == NSAccessibility.Role.button.rawValue && $0.label.contains(text) }
    }

    var scrollView: NSScrollView? {
        Self.scrollView(in: self.host)
    }

    private static func scrollView(in view: NSView) -> NSScrollView? {
        view as? NSScrollView ?? view.subviews.lazy.compactMap { self.scrollView(in: $0) }.first
    }

    func click(_ element: PageElement) {
        let point = self.window.convertPoint(fromScreen: NSPoint(x: element.frame.minX + element.frame.width / 5, y: element.frame.midY))
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: self.window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            ).map(self.window.sendEvent)
        }
    }
}

private struct PageRoot<Content: View>: View {
    let path: PageScene.Path
    let content: Content

    var body: some View {
        if self.path.isShown {
            self.content
        }
    }
}

@MainActor
struct PageElement {
    let object: NSObject

    var label: String {
        let label: String = self.read("accessibilityLabel") ?? ""
        return label.isEmpty && self.role == NSAccessibility.Role.staticText.rawValue ? self.read("accessibilityValue") ?? "" : label
    }

    var value: String {
        self.read("accessibilityValue") ?? ""
    }

    var identifier: String {
        self.read("accessibilityIdentifier") ?? ""
    }

    var isEnabled: Bool {
        self.object.value(forKey: "accessibilityEnabled") as? Bool ?? false
    }

    var role: String {
        self.read("accessibilityRole") ?? ""
    }

    var frame: CGRect {
        guard self.object.responds(to: NSSelectorFromString("accessibilityFrame")) else { return .zero }
        return (self.object.value(forKey: "accessibilityFrame") as? NSValue)?.rectValue ?? .zero
    }

    var descendants: [PageElement] {
        let children: [NSObject] = self.read("accessibilityChildren") ?? []
        return children.map(PageElement.init).flatMap { [$0] + $0.descendants }
    }

    private func read<Value>(_ name: String) -> Value? {
        let selector = NSSelectorFromString(name)
        guard self.object.responds(to: selector) else { return nil }
        return self.object.perform(selector)?.takeUnretainedValue() as? Value
    }
}

extension PageElement: CustomReflectable {
    nonisolated var customMirror: Mirror {
        Mirror(self, children: [])
    }
}
