import AppKit
import SwiftUI

struct WinampPointerArea: NSViewRepresentable {
    let winamp: WinampPlayer
    let scale: CGFloat

    func makeNSView(context _: Context) -> WinampPointerView {
        WinampPointerView()
    }

    func updateNSView(_ view: WinampPointerView, context _: Context) {
        view.model = self.winamp
        view.scale = self.scale
        self.winamp.openMenu = { [weak view] in view?.openMenu() }
    }
}

struct WinampPlaylistPointerArea: NSViewRepresentable {
    let playlist: WinampPlaylist
    let scale: CGFloat

    func makeNSView(context _: Context) -> WinampPlaylistPointerView {
        WinampPlaylistPointerView()
    }

    func updateNSView(_ view: WinampPlaylistPointerView, context: Context) {
        view.model = self.playlist
        view.playlist = self.playlist
        view.environment = context.environment
        view.scale = self.scale
        self.playlist.openSongMenu = { [weak view] in view?.openSongMenu() }
        self.playlist.openQueueMenu = { [weak view] in view?.openQueueMenu() }
    }
}

class WinampPointerView: NSView {
    var model: (any WinampPointerModel)?
    var scale: CGFloat = 1
    var popUp: (NSMenu, NSPoint, NSView) -> Void = { $0.popUp(positioning: nil, at: $1, in: $2) }

    override var isFlipped: Bool {
        true
    }

    override var mouseDownCanMoveWindow: Bool {
        false
    }

    override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        switch self.model?.press(at: self.skinPoint(of: event), clickCount: event.clickCount) {
        case .windowDrag: self.window?.performDrag(with: event)
        case .titleBarDoubleClick: self.window?.performTitleBarDoubleClick()
        case .control, .nothing, nil: break
        }
    }

    override func mouseDragged(with event: NSEvent) {
        self.model?.drag(to: self.skinPoint(of: event))
    }

    override func mouseUp(with event: NSEvent) {
        self.model?.release(at: self.skinPoint(of: event))
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        self.model.map { WinampNativeMenu($0.menu(at: self.skinPoint(of: event))) }
    }

    func openMenu() {
        guard let model else { return }
        self.open(WinampNativeMenu(model.menu), under: WinampSprite.menu.frame)
    }

    func open(_ menu: NSMenu, under button: CGRect) {
        self.popUp(menu, NSPoint(x: button.minX * self.scale, y: button.maxY * self.scale), self)
    }

    private func skinPoint(of event: NSEvent) -> CGPoint {
        let point = self.convert(event.locationInWindow, from: nil)
        return CGPoint(x: point.x / self.scale, y: point.y / self.scale)
    }
}

final class WinampPlaylistPointerView: WinampPointerView {
    var playlist: WinampPlaylist?
    var environment = EnvironmentValues()

    func openSongMenu() {
        guard let playlist else { return }
        let menu = WinampSongMenu(winamp: playlist.winamp).environment(\.self, self.environment)
        self.open(NSHostingMenu(rootView: menu), under: WinampButton.more.frame.offsetBy(dx: 0, dy: playlist.layout.lowerStretch))
    }

    func openQueueMenu() {
        guard let playlist else { return }
        self.open(WinampNativeMenu(playlist.queueMenu), under: WinampSprite.pressedList.frame.offsetBy(dx: 0, dy: playlist.layout.lowerStretch))
    }

    override func scrollWheel(with event: NSEvent) {
        guard let playlist else { return }
        let unit = event.hasPreciseScrollingDeltas ? 1 / self.scale : playlist.metrics.rowHeight
        playlist.scroll(by: -event.scrollingDeltaY * unit)
    }
}
