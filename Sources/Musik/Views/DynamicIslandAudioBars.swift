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
    private struct CaptureStatus {
        var lastPublishCount: UInt64
        var lastPublishAt: CFTimeInterval
        var silentSince: CFTimeInterval?
    }

    private enum CaptureState {
        case idle
        case waiting(tap: any AudioSpectrumCapturing, startedAt: CFTimeInterval, status: CaptureStatus)
        case live(tap: any AudioSpectrumCapturing, status: CaptureStatus)
    }

    private struct LayoutState: Equatable {
        let size: CGSize
        let reduceMotion: Bool
        let isLive: Bool
    }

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
    private static let silenceTimeout: CFTimeInterval = 8

    var reduceMotion = false {
        didSet {
            if self.reduceMotion != oldValue {
                self.refresh()
            }
        }
    }

    var captureFactory: () -> any AudioSpectrumCapturing = { AudioSpectrumTap() }
    var hasCapturePermission: () -> Bool = { CGPreflightScreenCaptureAccess() }

    private let layers = (0 ..< DynamicIslandAudioBarsView.barCount).map { _ in CALayer() }
    private var captureState = CaptureState.idle
    private var updateTask: Task<Void, Never>?
    private var retryTask: Task<Void, Never>?
    private var displayed = DynamicIslandAudioBarsView.stillLevels
    private var laidOut: LayoutState?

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

    private var hasCapture: Bool {
        if case .idle = self.captureState {
            return false
        }
        return true
    }

    private var isLive: Bool {
        if case .live = self.captureState {
            return true
        }
        return false
    }

    private func refresh() {
        self.cancelCaptureAndTasks()
        self.laidOut = nil
        guard self.window != nil else { return }
        guard !self.reduceMotion else {
            self.updatePresentation()
            return
        }
        self.displayed = Self.stillLevels
        self.updatePresentation()
        guard !UITestConfig.isUITestMode else { return }
        self.beginCapture()
    }

    private func cancelCaptureAndTasks() {
        self.updateTask?.cancel()
        self.updateTask = nil
        self.retryTask?.cancel()
        self.retryTask = nil
        self.stopCapture()
    }

    private func beginCapture() {
        self.attemptCapture()
        guard !self.hasCapture else { return }
        self.scheduleCaptureRetry()
    }

    private func updatePresentation() {
        guard self.bounds.height > 0 else { return }
        let state = LayoutState(size: self.bounds.size, reduceMotion: self.reduceMotion, isLive: self.isLive)
        guard state != self.laidOut else { return }
        self.laidOut = state
        if self.reduceMotion {
            self.stopAnimations()
            self.render(levels: Self.stillLevels)
        } else if self.isLive {
            self.render(levels: self.displayed)
        } else {
            self.startFallbackAnimation()
        }
    }

    private func attemptCapture() {
        guard !self.hasCapture, self.window != nil, !self.reduceMotion else { return }
        guard self.hasCapturePermission() else { return }
        let tap = self.captureFactory()
        do {
            try tap.start()
            let now = CACurrentMediaTime()
            let status = CaptureStatus(lastPublishCount: tap.snapshot.publishCount, lastPublishAt: now, silentSince: nil)
            self.captureState = .waiting(tap: tap, startedAt: now, status: status)
            self.startLiveTask()
            self.liveTick()
        } catch {
            self.captureState = .idle
        }
    }

    private func scheduleCaptureRetry() {
        self.retryTask?.cancel()
        self.retryTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.retryInterval)
                guard !Task.isCancelled, let self, self.window != nil, !self.reduceMotion, !self.hasCapture else { return }
                self.attemptCapture()
                guard !self.hasCapture else { return }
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
        switch self.captureState {
        case .idle:
            return
        case let .waiting(tap, startedAt, status):
            self.liveTickWaiting(tap: tap, startedAt: startedAt, status: status)
        case let .live(tap, status):
            self.liveTickLive(tap: tap, status: status)
        }
    }

    private func liveTickWaiting(tap: any AudioSpectrumCapturing, startedAt: CFTimeInterval, status: CaptureStatus) {
        let snapshot = tap.snapshot
        let now = CACurrentMediaTime()
        guard snapshot.hasObservedAudio else {
            if now - startedAt > Self.startupTimeout {
                self.recoverCapture()
            }
            return
        }
        let publishAt = snapshot.publishCount != status.lastPublishCount ? now : status.lastPublishAt
        guard now - publishAt <= Self.stallTimeout else {
            self.recoverCapture()
            return
        }
        let silentSince = Self.isSilent(snapshot.levels) ? now : nil
        let liveStatus = CaptureStatus(lastPublishCount: snapshot.publishCount, lastPublishAt: publishAt, silentSince: silentSince)
        self.captureState = .live(tap: tap, status: liveStatus)
        self.stopAnimations()
        self.displayed = snapshot.levels
        self.render(levels: self.displayed)
    }

    private func liveTickLive(tap: any AudioSpectrumCapturing, status: CaptureStatus) {
        let snapshot = tap.snapshot
        let now = CACurrentMediaTime()
        var status = status
        if snapshot.publishCount != status.lastPublishCount {
            status.lastPublishCount = snapshot.publishCount
            status.lastPublishAt = now
        }
        guard now - status.lastPublishAt <= Self.stallTimeout else {
            self.recoverCapture()
            return
        }
        if Self.isSilent(snapshot.levels) {
            status.silentSince = status.silentSince ?? now
        } else {
            status.silentSince = nil
        }
        if let silentSince = status.silentSince, now - silentSince > Self.silenceTimeout {
            self.recoverCapture()
            return
        }
        self.captureState = .live(tap: tap, status: status)
        self.displayed = self.displayed.interpolating(toward: snapshot.levels, factor: 0.55)
        self.render(levels: self.displayed)
    }

    private func recoverCapture() {
        self.cancelCaptureAndTasks()
        self.displayed = Self.stillLevels
        self.laidOut = nil
        self.updatePresentation()
        self.beginCapture()
    }

    private func stopCapture() {
        switch self.captureState {
        case let .waiting(tap, _, _), let .live(tap, _):
            tap.stop()
        case .idle:
            break
        }
        self.captureState = .idle
    }
}

extension DynamicIslandAudioBarsView {
    private func startFallbackAnimation() {
        let height = self.bounds.height
        guard height > 0 else { return }
        let animates = self.window != nil && !self.reduceMotion
        self.stopAnimations()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (index, layer) in self.layers.enumerated() {
            let values = DynamicIslandEqualizerLevels.keyframes(band: index).map { height * CGFloat($0) }
            layer.bounds.size = CGSize(width: Self.barWidth, height: values.first ?? 0)
            layer.position = self.barPosition(index: index, height: height)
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
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (index, layer) in self.layers.enumerated() {
            let level = CGFloat(min(max(levels[index], 0), 1))
            layer.bounds.size = CGSize(width: Self.barWidth, height: max(Self.barWidth, height * level))
            layer.position = self.barPosition(index: index, height: height)
        }
        CATransaction.commit()
    }

    private func barPosition(index: Int, height: CGFloat) -> CGPoint {
        let originX = (self.bounds.width - Self.contentWidth) / 2
        return CGPoint(x: originX + CGFloat(index) * (Self.barWidth + Self.barSpacing) + Self.barWidth / 2, y: height)
    }

    private static func isSilent(_ levels: AudioSpectrumLevels) -> Bool {
        (0 ..< AudioSpectrumLevels.bandCount).allSatisfy { levels[$0] <= AudioSpectrumLevels.minimum + 0.001 }
    }
}
