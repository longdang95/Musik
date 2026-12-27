import SwiftUI

struct InitialFocus: NSViewRepresentable {
    final class View: NSView {
        override var acceptsFirstResponder: Bool {
            true
        }

        override var canBecomeKeyView: Bool {
            false
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            self.window?.initialFirstResponder = self
        }

        override func hitTest(_: NSPoint) -> NSView? {
            nil
        }
    }

    func makeNSView(context _: Context) -> View {
        View()
    }

    func updateNSView(_ view: View, context _: Context) {
        view.window?.initialFirstResponder = view
    }
}
