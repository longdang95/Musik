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

    private static let animationKey = "dynamicIslandEqualizer"
    private static let stillLevels = AudioSpectrumLevels(values: [0.34, 0.62, 0.88, 0.52, 0.74, 0.45, 0.3])
    private static let refreshInterval = Duration.milliseconds(33)
    private static let retryInterval = Duration.seconds(2)
    private static let startupTimeout: CFTimeInterval = 8
    private static let stallTimeout: CFTimeInterval = 2.5

    var reduceMotion = false {
        didSet {
            if self.reduceMotion != oldValue {
                self.refresh()
            }
        }
    }

    var captureFactory: () -> any AudioSpectrumCapturing = { AudioSpectrumTap() }
    var hasCapturePermission: () -> Bool = { CGPreflightScreenCaptureAccess() }
    var requestCapturePermission: () -> Bool = { CGRequestScreenCaptureAccess() }

    private let layers = (0 ..< DynamicIslandAudioBarsView.barCount).map { _ in CALayer() }
    private var capture: (any AudioSpectrumCapturing)?
    private var updateTask: Task<Void, Never>?
    private var retryTask: Task<Void, Never>?
    private var displayed = DynamicIslandAudioBarsView.stillLevels
    private var isLive = false
    private var requestedPermission = false
    private var captureStartedAt: CFTimeInterval = 0
    private var lastPublishCount: UInt64 = 0
    private var lastPublishAt: CFTimeInterval = 0

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        self.wantsLayer = true
        for layer in self.layers {
            layer.anchorPoint = CGPoint(x: 0.5, y: 1)
            layer.cornerRadius = Self.barWidth / 2
            self.layer?.addSublayer(layer)
        }
        self.updateColors()
        self.render(levels: Self.stillLevels)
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
        self.updatePresentation()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        self.refresh()
    }

    private func refresh() {
        self.updateTask?.cancel()
        self.updateTask = nil
        self.retryTask?.cancel()
        self.retryTask = nil
        self.stopCapture()
        guard self.window != nil else { return }
        guard !self.reduceMotion else {
            self.stopAnimations()
            self.displayed = Self.stillLevels
            self.render(levels: Self.stillLevels)
            return
        }
        self.displayed = Self.stillLevels
        self.startFallbackAnimation()
        guard !UITestConfig.isUITestMode else { return }
        self.attemptCapture()
        guard self.capture == nil else { return }
        self.scheduleCaptureRetry()
    }

    private func updatePresentation() {
        guard self.bounds.height > 0 else { return }
        if self.reduceMotion {
            self.render(levels: Self.stillLevels)
        } else if self.isLive {
            self.render(levels: self.displayed)
        } else {
            self.startFallbackAnimation()
        }
    }

    private func attemptCapture() {
        guard self.capture == nil, self.window != nil, !self.reduceMotion else { return }
        if !self.hasCapturePermission() {
            guard !self.requestedPermission else { return }
            self.requestedPermission = true
            _ = self.requestCapturePermission()
        }
        guard self.hasCapturePermission() else { return }
        let tap = self.captureFactory()
        do {
            try tap.start()
            self.capture = tap
            let now = CACurrentMediaTime()
            self.captureStartedAt = now
            self.lastPublishAt = now
            self.lastPublishCount = tap.snapshot.publishCount
            self.startLiveTask()
            self.liveTick()
        } catch {
            self.isLive = false
        }
    }

    private func scheduleCaptureRetry() {
        self.retryTask?.cancel()
        self.retryTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.retryInterval)
                guard !Task.isCancelled, let self, self.window != nil, !self.reduceMotion, self.capture == nil else { return }
                self.attemptCapture()
                guard self.capture == nil else { return }
            }
        }
    }

    private func startLiveTask() {
        self.updateTask?.cancel()
        self.updateTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.refreshInterval)
                guard !Task.isCancelled, let self, self.window != nil, !self.reduceMotion else { return }
                self.liveTick()
            }
        }
    }

    private func liveTick() {
        guard let capture = self.capture else { return }
        let snapshot = capture.snapshot
        let now = CACurrentMediaTime()
        guard snapshot.hasObservedAudio else {
            if now - self.captureStartedAt > Self.startupTimeout {
                self.recoverCapture()
            }
            return
        }
        if snapshot.publishCount != self.lastPublishCount {
            self.lastPublishCount = snapshot.publishCount
            self.lastPublishAt = now
        }
        guard now - self.lastPublishAt <= Self.stallTimeout else {
            self.recoverCapture()
            return
        }
        if !self.isLive {
            self.isLive = true
            self.stopAnimations()
            self.displayed = snapshot.levels
        }
        self.displayed = self.displayed.interpolating(toward: snapshot.levels, factor: 0.55)
        self.render(levels: self.displayed)
    }

    private func recoverCapture() {
        self.updateTask?.cancel()
        self.updateTask = nil
        self.retryTask?.cancel()
        self.retryTask = nil
        self.stopCapture()
        self.displayed = Self.stillLevels
        self.startFallbackAnimation()
        self.attemptCapture()
        guard self.capture == nil else { return }
        self.scheduleCaptureRetry()
    }

    private func stopCapture() {
        self.capture?.stop()
        self.capture = nil
        self.isLive = false
    }

    private func startFallbackAnimation() {
        let height = self.bounds.height
        guard height > 0 else { return }
        let originX = (self.bounds.width - Self.contentWidth) / 2
        let animates = self.window != nil && !self.reduceMotion
        self.stopAnimations()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (index, layer) in self.layers.enumerated() {
            let values = DynamicIslandEqualizerLevels.keyframes(band: index).map { height * CGFloat($0) }
            layer.bounds.size = CGSize(width: Self.barWidth, height: values.first ?? 0)
            layer.position = CGPoint(x: originX + CGFloat(index) * (Self.barWidth + Self.barSpacing) + Self.barWidth / 2, y: height)
            guard animates else { continue }
            let animation = CAKeyframeAnimation(keyPath: "bounds.size.height")
            animation.values = values
            animation.duration = DynamicIslandEqualizerLevels.loopDuration
            animation.repeatCount = .infinity
            animation.timingFunction = CAMediaTimingFunction(name: .linear)
            animation.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) + Double(index) * 0.12
            animation.fillMode = .backwards
            layer.add(animation, forKey: Self.animationKey)
        }
        CATransaction.commit()
    }

    private func stopAnimations() {
        self.layers.forEach { $0.removeAllAnimations() }
    }

    private func updateColors() {
        self.effectiveAppearance.performAsCurrentDrawingAppearance {
            let color = PackageResourceLookup.brandAccentNSColor.cgColor
            self.layers.forEach { $0.backgroundColor = color }
        }
    }

    private func render(levels: AudioSpectrumLevels) {
        let height = self.bounds.height
        guard height > 0 else { return }
        let originX = (self.bounds.width - Self.contentWidth) / 2
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (index, layer) in self.layers.enumerated() {
            let level = CGFloat(min(max(levels[index], 0), 1))
            layer.bounds.size = CGSize(width: Self.barWidth, height: max(Self.barWidth, height * level))
            layer.position = CGPoint(x: originX + CGFloat(index) * (Self.barWidth + Self.barSpacing) + Self.barWidth / 2, y: height)
        }
        CATransaction.commit()
    }
}
