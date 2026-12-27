import AppKit
import SwiftUI

struct WinampVisualizer: NSViewRepresentable {
    static let frame = CGRect(x: 24, y: 43, width: WinampVisualizerRenderer.columns, height: WinampVisualizerRenderer.rows)

    let colors: [SkinColor]
    let mode: WinampVisualizerMode
    let isPlaying: Bool

    func makeNSView(context _: Context) -> WinampVisualizerView {
        WinampVisualizerView()
    }

    func updateNSView(_ view: WinampVisualizerView, context: Context) {
        view.content = WinampVisualizerView.Content(
            colors: self.colors, mode: self.mode, isPlaying: self.isPlaying, reduceMotion: context.environment.accessibilityReduceMotion
        )
    }
}

final class WinampVisualizerView: NSView {
    struct Content: Equatable {
        let colors: [SkinColor]
        let mode: WinampVisualizerMode
        let isPlaying: Bool
        let reduceMotion: Bool
    }

    private static let animationKey = "fallback"

    let spectrum = AudioSpectrumMonitor()
    let display = CALayer()
    var isWindowVisible: (NSWindow) -> Bool = { $0.occlusionState.contains(.visible) }

    var content: Content? {
        didSet {
            guard self.content != oldValue else { return }
            self.update()
        }
    }

    private var renderer: WinampVisualizerRenderer?

    override init(frame: NSRect) {
        super.init(frame: frame)
        self.wantsLayer = true
        self.display.magnificationFilter = .nearest
        self.display.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull()]
        self.layer?.addSublayer(self.display)
        self.spectrum.onUpdate = { [weak self] in self?.show() }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    override func layout() {
        super.layout()
        self.display.frame = self.bounds
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        NotificationCenter.default.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: nil)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window {
            NotificationCenter.default.addObserver(
                self, selector: #selector(self.windowVisibilityChanged), name: NSWindow.didChangeOcclusionStateNotification, object: window
            )
        }
        self.update()
    }

    @objc private func windowVisibilityChanged(_: Notification) {
        self.update()
    }

    private func update() {
        guard let content, content.isPlaying, content.mode != .off else {
            self.stop(showing: nil)
            return
        }
        guard !content.reduceMotion else {
            self.stop(showing: WinampVisualizerFallback.still(colors: content.colors, mode: content.mode))
            return
        }
        guard let window, self.isWindowVisible(window) else {
            self.stop(showing: self.display.contents)
            return
        }
        self.renderer = WinampVisualizerRenderer(colors: content.colors, mode: content.mode)
        if !self.spectrum.isRunning {
            self.spectrum.start(bandCount: WinampVisualizerRenderer.bandCount)
        }
        self.show()
    }

    private func stop(showing contents: Any?) {
        self.spectrum.stop()
        self.display.removeAllAnimations()
        self.display.contents = contents
    }

    private func show() {
        if let live = self.spectrum.live {
            self.display.removeAllAnimations()
            self.display.contents = self.renderer?.image(for: live)
        } else if let content {
            let images = WinampVisualizerFallback.loop(colors: content.colors, mode: content.mode)
            let animation = CAKeyframeAnimation(keyPath: "contents")
            animation.values = images
            animation.calculationMode = .discrete
            animation.duration = WinampVisualizerFallback.duration
            animation.repeatCount = .infinity
            self.display.contents = images.first
            self.display.add(animation, forKey: Self.animationKey)
        }
    }
}
