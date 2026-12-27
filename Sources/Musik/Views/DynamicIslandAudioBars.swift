import AppKit
import SwiftUI

struct DynamicIslandAudioBars: NSViewRepresentable {
    let style: DynamicIslandEqualizerStyle

    func makeNSView(context _: Context) -> DynamicIslandAudioBarsView {
        let view = DynamicIslandAudioBarsView(frame: .zero)
        view.style = self.style
        return view
    }

    func updateNSView(_ view: DynamicIslandAudioBarsView, context: Context) {
        view.style = self.style
        view.reduceMotion = context.environment.accessibilityReduceMotion
    }
}

final class DynamicIslandAudioBarsView: NSView {
    private struct LayoutState: Equatable {
        let size: CGSize
        let style: DynamicIslandEqualizerStyle
        let reduceMotion: Bool
        let isLive: Bool
    }

    var style = DynamicIslandEqualizerStyle() {
        didSet {
            guard self.style != oldValue else { return }
            self.laidOut = nil
            self.renderer = nil
            if self.style.bandCount != oldValue.bandCount {
                self.restartCapture()
            }
            self.updatePresentation()
        }
    }

    var reduceMotion = false {
        didSet {
            if self.reduceMotion != oldValue {
                self.refresh()
            }
        }
    }

    let spectrum = AudioSpectrumMonitor()

    private var displayed = AudioSpectrumLevels.still(count: DynamicIslandEqualizerStyle().bandCount)
    private var renderer: DynamicIslandLiveEqualizerRenderer?
    private var laidOut: LayoutState?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        self.wantsLayer = true
        self.spectrum.onUpdate = { [weak self] in self?.showSpectrum() }
        if self.bounds.width > 0, self.bounds.height > 0 {
            self.installRenderer(levels: self.stillLevels)
        }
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
        self.renderer = nil
        self.updatePresentation()
    }

    override func layout() {
        super.layout()
        self.updatePresentation()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        self.refresh()
    }

    private var stillLevels: AudioSpectrumLevels {
        .still(count: self.style.bandCount)
    }

    private func refresh() {
        self.spectrum.stop()
        self.laidOut = nil
        guard self.window != nil else { return }
        self.displayed = self.stillLevels
        self.updatePresentation()
        guard !self.reduceMotion else { return }
        self.spectrum.start(bandCount: self.style.bandCount)
    }

    private func restartCapture() {
        self.spectrum.stop()
        self.displayed = self.stillLevels
        guard self.window != nil, !self.reduceMotion else { return }
        self.spectrum.start(bandCount: self.style.bandCount, afterRetryInterval: true)
    }

    private func showSpectrum() {
        guard let levels = self.spectrum.live?.levels else {
            self.displayed = self.stillLevels
            self.updatePresentation()
            return
        }
        if self.laidOut?.isLive == true {
            self.displayed = self.displayed.interpolating(toward: levels, factor: 0.55)
            self.renderer?.render(self.displayed)
        } else {
            self.displayed = levels
            self.updatePresentation()
        }
    }

    private func updatePresentation() {
        guard self.bounds.width > 0, self.bounds.height > 0 else { return }
        let state = LayoutState(size: self.bounds.size, style: self.style, reduceMotion: self.reduceMotion, isLive: self.spectrum.live != nil)
        guard state != self.laidOut else { return }
        self.laidOut = state
        self.renderer = nil
        if self.reduceMotion {
            self.installRenderer(levels: self.stillLevels)
        } else if state.isLive {
            self.installRenderer(levels: self.displayed)
        } else {
            self.installFallbackAnimation()
        }
    }
}

extension DynamicIslandAudioBarsView {
    private func accentColor() -> CGColor {
        var accent = PackageResourceLookup.brandAccentNSColor.cgColor
        self.effectiveAppearance.performAsCurrentDrawingAppearance {
            accent = PackageResourceLookup.brandAccentNSColor.cgColor
        }
        return accent
    }

    private func installRenderer(levels: AudioSpectrumLevels) {
        guard let host = self.layer, self.bounds.width > 0, self.bounds.height > 0 else { return }
        let renderer = DynamicIslandLiveEqualizerRenderer(
            bounds: self.bounds,
            accent: self.accentColor(),
            style: self.style
        )
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        host.sublayers = renderer.layers
        CATransaction.commit()
        renderer.render(levels)
        self.renderer = renderer
    }

    private func installFallbackAnimation() {
        guard let host = self.layer, self.bounds.width > 0, self.bounds.height > 0 else { return }
        let builder = DynamicIslandEqualizerLayers(
            bounds: self.bounds,
            accent: self.accentColor(),
            animated: !self.reduceMotion && self.window != nil
        )
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        host.sublayers = builder.make(self.style)
        CATransaction.commit()
        self.renderer = nil
    }
}
