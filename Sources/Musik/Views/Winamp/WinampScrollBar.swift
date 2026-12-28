import AppKit
import SwiftUI

extension EnvironmentValues {
    @Entry var winampSkin: WinampSkin?
}

extension View {
    func winampScrollBar() -> some View {
        self.modifier(WinampScrollBarModifier())
    }
}

private struct WinampScrollBarModifier: ViewModifier {
    @Environment(\.winampSkin) private var skin

    func body(content: Content) -> some View {
        if let skin {
            HStack(spacing: 0) {
                content.scrollIndicators(.never, axes: .vertical)
                WinampScrollBar(skin: skin).frame(width: WinampScrollGeometry.width)
            }
        } else {
            content
        }
    }
}

private struct WinampScrollBar: NSViewRepresentable {
    let skin: WinampSkin

    func makeNSView(context _: Context) -> WinampScrollBarView {
        WinampScrollBarView()
    }

    func updateNSView(_ view: WinampScrollBarView, context: Context) {
        view.show(self.skin, highContrast: context.environment.colorSchemeContrast == .increased)
    }

    static func dismantleNSView(_ view: WinampScrollBarView, coordinator _: ()) {
        view.detach()
    }
}
