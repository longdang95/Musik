import AppKit
import SwiftUI

struct WinampPlaylistPointerArea: NSViewRepresentable {
    let playlist: WinampPlaylist
    let scale: CGFloat

    func makeNSView(context _: Context) -> WinampPlaylistPointerView {
        WinampPlaylistPointerView()
    }

    func updateNSView(_ view: WinampPlaylistPointerView, context _: Context) {
        view.playlist = self.playlist
        view.scale = self.scale
    }
}

final class WinampPlaylistPointerView: WinampMouseView {
    var playlist: WinampPlaylist?

    override func mouseDown(with event: NSEvent) {
        guard self.playlist?.press(at: self.skinPoint(of: event), clickCount: event.clickCount) == .windowDrag else { return }
        self.window?.performDrag(with: event)
    }

    override func mouseDragged(with event: NSEvent) {
        self.playlist?.drag(to: self.skinPoint(of: event))
    }

    override func mouseUp(with event: NSEvent) {
        self.playlist?.release(at: self.skinPoint(of: event))
    }

    override func scrollWheel(with event: NSEvent) {
        let unit = event.hasPreciseScrollingDeltas ? 1 / self.scale : WinampPlaylistRow.height
        self.playlist?.scroll(by: -event.scrollingDeltaY * unit)
    }
}
