import AppKit
import SwiftUI

struct DynamicIslandEqualizer: View {
    static let width: CGFloat = 16

    let skin: DynamicIslandEqualizerSkin
    let isPlaying: Bool
    let size: CGFloat

    var body: some View {
        if !self.isPlaying {
            NowPlayingIndicator(isPlaying: false, size: self.size)
        } else if self.skin == .classicBars {
            DynamicIslandAudioBars()
                .frame(width: Self.width, height: self.size)
        } else {
            DynamicIslandEqualizerLayerView(skin: self.skin)
                .frame(width: Self.width, height: self.size)
        }
    }
}

struct DynamicIslandEqualizerLayerView: NSViewRepresentable {
    let skin: DynamicIslandEqualizerSkin

    func makeNSView(context _: Context) -> DynamicIslandEqualizerHostView {
        DynamicIslandEqualizerHostView()
    }

    func updateNSView(_ view: DynamicIslandEqualizerHostView, context: Context) {
        view.skin = self.skin
        view.reduceMotion = context.environment.accessibilityReduceMotion
    }
}

final class DynamicIslandEqualizerHostView: NSView {
    private struct LayoutState: Equatable {
        let size: CGSize
        let skin: DynamicIslandEqualizerSkin
        let reduceMotion: Bool
        let isInWindow: Bool
    }

    var skin = DynamicIslandEqualizerSkin.spectrum {
        didSet {
            if self.skin != oldValue {
                self.needsLayout = true
            }
        }
    }

    var reduceMotion = false {
        didSet {
            if self.reduceMotion != oldValue {
                self.needsLayout = true
            }
        }
    }

    private var laidOut: LayoutState?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        self.wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isFlipped: Bool {
        true
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        self.laidOut = nil
        self.needsLayout = true
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        self.laidOut = nil
        self.needsLayout = true
    }

    override func layout() {
        super.layout()
        let state = LayoutState(size: self.bounds.size, skin: self.skin, reduceMotion: self.reduceMotion, isInWindow: self.window != nil)
        guard state != self.laidOut, let host = self.layer else { return }
        self.laidOut = state
        var accent = PackageResourceLookup.brandAccentNSColor.cgColor
        self.effectiveAppearance.performAsCurrentDrawingAppearance {
            accent = PackageResourceLookup.brandAccentNSColor.cgColor
        }
        let builder = DynamicIslandEqualizerLayers(bounds: self.bounds, accent: accent, animated: !state.reduceMotion && state.isInWindow)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        host.sublayers = builder.make(self.skin)
        CATransaction.commit()
    }
}
