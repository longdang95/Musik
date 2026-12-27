import CoreGraphics
import Foundation
import QuartzCore

@MainActor
final class AudioSpectrumMonitor {
    private struct Capture {
        let tap: any AudioSpectrumCapturing
        let startedAt: CFTimeInterval
        var lastPublishCount: UInt64
        var lastPublishAt: CFTimeInterval
        var silentSince: CFTimeInterval?
    }

    private static let refreshInterval = Duration.milliseconds(33)
    private static let retryInterval = Duration.seconds(2)
    private static let startupTimeout: CFTimeInterval = 8
    private static let stallTimeout: CFTimeInterval = 2.5
    private static let silenceTimeout: CFTimeInterval = 8

    var captureFactory: (Int) -> any AudioSpectrumCapturing = { AudioSpectrumTap(source: PlayerService.shared?.audioSource ?? .web, bandCount: $0) }
    var hasCapturePermission: () -> Bool = { CGPreflightScreenCaptureAccess() }
    var onUpdate: (() -> Void)?

    private(set) var live: AudioSpectrumState?
    private var bandCount = 0
    private var capture: Capture?
    private var task: Task<Void, Never>?

    var isRunning: Bool {
        self.task != nil
    }

    func start(bandCount: Int, afterRetryInterval isDelayed: Bool = false) {
        self.stop()
        guard !UITestConfig.isUITestMode else { return }
        self.bandCount = bandCount
        self.task = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: self?.capture == nil ? Self.retryInterval : Self.refreshInterval)
                guard !Task.isCancelled, let self else { return }
                self.advance()
            }
        }
        if !isDelayed {
            self.advance()
        }
    }

    func stop() {
        self.task?.cancel()
        self.task = nil
        self.endCapture()
    }

    private func endCapture() {
        self.capture?.tap.stop()
        self.capture = nil
        self.live = nil
    }

    private func advance() {
        if self.capture == nil {
            self.beginCapture()
        }
        self.readCapture()
    }

    private func beginCapture() {
        guard self.hasCapturePermission() else { return }
        let tap = self.captureFactory(self.bandCount)
        do {
            try tap.start()
            let now = CACurrentMediaTime()
            self.capture = Capture(tap: tap, startedAt: now, lastPublishCount: tap.snapshot.publishCount, lastPublishAt: now)
        } catch {
            self.capture = nil
        }
    }

    private func readCapture() {
        guard var capture = self.capture else { return }
        let snapshot = capture.tap.snapshot
        let now = CACurrentMediaTime()
        if snapshot.publishCount != capture.lastPublishCount {
            capture.lastPublishCount = snapshot.publishCount
            capture.lastPublishAt = now
        }
        capture.silentSince = snapshot.hasObservedAudio && snapshot.levels.isSilent ? capture.silentSince ?? now : nil
        self.capture = capture
        guard !Self.hasFailed(capture, hasObservedAudio: snapshot.hasObservedAudio, at: now) else {
            self.endCapture()
            self.onUpdate?()
            self.advance()
            return
        }
        guard snapshot.hasObservedAudio else { return }
        self.live = snapshot
        self.onUpdate?()
    }

    private static func hasFailed(_ capture: Capture, hasObservedAudio: Bool, at now: CFTimeInterval) -> Bool {
        guard hasObservedAudio else { return now - capture.startedAt > self.startupTimeout }
        return now - capture.lastPublishAt > self.stallTimeout || now - (capture.silentSince ?? now) > self.silenceTimeout
    }
}
