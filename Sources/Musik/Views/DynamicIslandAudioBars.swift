import AppKit
import CoreGraphics
import SwiftUI

struct DynamicIslandAudioBars: NSViewRepresentable {
    func makeNSView(context _: Context) -> DynamicIslandAudioBarsView {
        DynamicIslandAudioBarsView(frame: .zero)
    }

    func updateNSView(_ view: DynamicIslandAudioBarsView, context: Context) {
        view.reduceMotion = context.environment.accessibilityReduceMotion
    }
}

final class DynamicIslandAudioBarsView: NSView {
    static let barCount = AudioSpectrumLevels.bandCount
    static let barWidth: CGFloat = 1.4
    static let barSpacing: CGFloat = 1
    static var contentWidth: CGFloat {
        CGFloat(self.barCount) * self.barWidth + CGFloat(self.barCount - 1) * self.barSpacing
    }

    private static let stillLevels = AudioSpectrumLevels(values: [0.34, 0.62, 0.88, 0.52, 0.74, 0.45, 0.3])
    private static let refreshInterval = Duration.milliseconds(33)

    var reduceMotion = false {
        didSet {
            if self.reduceMotion != oldValue {
                self.refresh()
            }
        }
    }

    private let layers = (0 ..< DynamicIslandAudioBarsView.barCount).map { _ in CALayer() }
    private var capture: AudioSpectrumTap?
    private var updateTask: Task<Void, Never>?
    private var displayed = DynamicIslandAudioBarsView.stillLevels
    private var startedAt = CACurrentMediaTime()
    private var nextCaptureAttempt: CFTimeInterval = 0

    var barLayerCount: Int {
        self.layers.count
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        self.wantsLayer = true
        for layer in self.layers {
            layer.anchorPoint = CGPoint(x: 0.5, y: 1)
            layer.cornerRadius = Self.barWidth / 2
            self.layer?.addSublayer(layer)
        }
        self.updateColors()
        self.render()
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
        self.updateColors()
    }

    override func layout() {
        super.layout()
        self.render()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        self.refresh()
    }

    private func refresh() {
        self.updateTask?.cancel()
        self.updateTask = nil
        guard self.window != nil else {
            self.stopCapture()
            return
        }
        guard !self.reduceMotion else {
            self.stopCapture()
            self.displayed = Self.stillLevels
            self.render()
            return
        }
        self.startedAt = CACurrentMediaTime()
        self.tick()
        self.updateTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.refreshInterval)
                guard !Task.isCancelled, let self else { return }
                self.tick()
            }
        }
    }

    private func tick() {
        self.startCaptureIfNeeded()
        let elapsed = CACurrentMediaTime() - self.startedAt
        let target: AudioSpectrumLevels = if let snapshot = self.capture?.snapshot, snapshot.hasObservedAudio {
            snapshot.levels
        } else {
            Self.syntheticLevels(at: elapsed)
        }
        self.displayed = self.displayed.interpolating(toward: target, factor: 0.55)
        self.render()
    }

    private func startCaptureIfNeeded() {
        let now = CACurrentMediaTime()
        guard self.capture == nil, !UITestConfig.isUITestMode, now >= self.nextCaptureAttempt else { return }
        self.nextCaptureAttempt = now + 2
        guard CGPreflightScreenCaptureAccess() else { return }
        let tap = AudioSpectrumTap()
        do {
            try tap.start()
            self.capture = tap
        } catch {
            self.nextCaptureAttempt = CACurrentMediaTime() + 2
        }
    }

    private func stopCapture() {
        self.capture?.stop()
        self.capture = nil
    }

    private func updateColors() {
        self.effectiveAppearance.performAsCurrentDrawingAppearance {
            let color = PackageResourceLookup.brandAccentNSColor.cgColor
            self.layers.forEach { $0.backgroundColor = color }
        }
    }

    private func render() {
        let height = self.bounds.height
        guard height > 0 else { return }
        let originX = (self.bounds.width - Self.contentWidth) / 2
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (index, layer) in self.layers.enumerated() {
            let level = CGFloat(min(max(self.displayed[index], 0), 1))
            layer.bounds.size = CGSize(width: Self.barWidth, height: max(Self.barWidth, height * level))
            layer.position = CGPoint(x: originX + CGFloat(index) * (Self.barWidth + Self.barSpacing) + Self.barWidth / 2, y: height)
        }
        CATransaction.commit()
    }

    private static func syntheticLevels(at time: TimeInterval) -> AudioSpectrumLevels {
        let values = (0 ..< AudioSpectrumLevels.bandCount).map { Float(DynamicIslandEqualizerLevels.level(band: $0, at: time)) }
        return AudioSpectrumLevels(values: values)
    }
}
