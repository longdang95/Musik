import AppKit
import SwiftUI

struct WinampPointerArea: NSViewRepresentable {
    let winamp: WinampPlayer
    let scale: CGFloat

    func makeNSView(context _: Context) -> WinampPointerView {
        WinampPointerView()
    }

    func updateNSView(_ view: WinampPointerView, context _: Context) {
        view.winamp = self.winamp
        view.scale = self.scale
        self.winamp.openMenu = { [weak view] in view?.openMenu() }
    }
}

class WinampMouseView: NSView {
    var scale: CGFloat = 1

    override var isFlipped: Bool {
        true
    }

    override var mouseDownCanMoveWindow: Bool {
        false
    }

    override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
        true
    }

    func skinPoint(of event: NSEvent) -> CGPoint {
        let point = self.convert(event.locationInWindow, from: nil)
        return CGPoint(x: point.x / self.scale, y: point.y / self.scale)
    }
}

final class WinampPointerView: WinampMouseView {
    var winamp: WinampPlayer?

    override func mouseDown(with event: NSEvent) {
        guard self.winamp?.press(at: self.skinPoint(of: event)) == .windowDrag else { return }
        self.window?.performDrag(with: event)
    }

    override func mouseDragged(with event: NSEvent) {
        self.winamp?.drag(to: self.skinPoint(of: event))
    }

    override func mouseUp(with event: NSEvent) {
        self.winamp?.release(at: self.skinPoint(of: event))
    }

    override func menu(for _: NSEvent) -> NSMenu? {
        self.winamp.map { WinampNativeMenu($0.menu) }
    }

    func openMenu() {
        guard let winamp else { return }
        let button = WinampSprite.menu.frame
        let corner = NSPoint(x: button.minX * self.scale, y: button.maxY * self.scale)
        WinampNativeMenu(winamp.menu).popUp(positioning: nil, at: corner, in: self)
    }
}
