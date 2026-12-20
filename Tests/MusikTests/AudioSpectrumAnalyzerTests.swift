import AppKit
import Foundation
import Testing
@testable import Musik

@Suite("Dynamic Island audio spectrum")
struct AudioSpectrumAnalyzerTests {
    private static let sampleRate: Float = 48000

    private static func sine(_ hertz: Float, duration: TimeInterval = 0.2, amplitude: Float = 1) -> [Float] {
        let count = Int(Self.sampleRate * Float(duration))
        let omega = 2 * Float.pi * hertz / Self.sampleRate
        return (0 ..< count).map { amplitude * sinf(omega * Float($0)) }
    }

    private static func levels(for samples: [Float]) -> AudioSpectrumLevels {
        let analyzer = AudioSpectrumAnalyzer(sampleRate: Self.sampleRate)
        samples.withUnsafeBufferPointer { buffer in
            guard let base = buffer.baseAddress else { return }
            _ = analyzer.push(left: base, right: nil, frameCount: buffer.count)
        }
        return analyzer.levels
    }

    @Test("A 1 kHz tone lights the middle band and leaves distant bands at rest")
    func toneSelectsBand() {
        let levels = Self.levels(for: Self.sine(1000))
        #expect(levels[3] > 0.7)
        #expect(levels[0] < 0.25)
        #expect(levels[6] < 0.25)
    }

    @Test("Low and high tones light the low and high bands", arguments: [(150, 1), (8000, 6)])
    func frequencyPlacesEnergy(hertz: Float, expectedBand: Int) {
        let levels = Self.levels(for: Self.sine(hertz))
        #expect(levels[expectedBand] > 0.7)
        #expect(levels[expectedBand] > levels[3] + 0.35)
    }

    @Test("Silence returns every band to the minimum level")
    func silenceStaysAtMinimum() {
        let levels = Self.levels(for: [Float](repeating: 0, count: Int(Self.sampleRate * 0.2)))
        for band in 0 ..< AudioSpectrumLevels.bandCount {
            #expect(levels[band] == AudioSpectrumLevels.minimum)
        }
    }

    @Test("Published levels stay within the drawable range and track sound appearing and fading")
    func levelsStayInRange() {
        let analyzer = AudioSpectrumAnalyzer(sampleRate: Self.sampleRate)
        let loud = Self.sine(1000, amplitude: 1)
        loud.withUnsafeBufferPointer { buffer in
            guard let base = buffer.baseAddress else { return }
            _ = analyzer.push(left: base, right: nil, frameCount: buffer.count)
        }
        let loudLevel = analyzer.levels[3]
        #expect(loudLevel > 0.7)
        #expect((AudioSpectrumLevels.minimum ... 1).contains(loudLevel))

        let silent = [Float](repeating: 0, count: Int(Self.sampleRate))
        silent.withUnsafeBufferPointer { buffer in
            guard let base = buffer.baseAddress else { return }
            _ = analyzer.push(left: base, right: nil, frameCount: buffer.count)
        }
        let fadedLevel = analyzer.levels[3]
        #expect(fadedLevel < 0.3)
        #expect(fadedLevel >= AudioSpectrumLevels.minimum)
        #expect((0 ..< AudioSpectrumLevels.bandCount).allSatisfy { (AudioSpectrumLevels.minimum ... 1).contains(analyzer.levels[$0]) })
    }
}

@MainActor
@Suite("Dynamic Island seven-bar indicator")
struct DynamicIslandAudioBarsTests {
    private final class FakeAudioSpectrumTap: AudioSpectrumCapturing {
        var snapshot = AudioSpectrumState()
        private(set) var startCount = 0
        private(set) var stopCount = 0

        func start() throws(EqualizerAudioEngine.StartFailure) {
            self.startCount += 1
        }

        func stop() {
            self.stopCount += 1
        }
    }

    @Test("Classic bars show seven layers inside the island indicator width")
    func sevenBarsFitTheIndicator() throws {
        let view = DynamicIslandAudioBarsView(frame: CGRect(x: 0, y: 0, width: DynamicIslandEqualizer.width, height: DynamicIslandLayout.indicatorSize))
        #expect(DynamicIslandAudioBarsView.barCount == 7)
        #expect(try #require(view.layer?.sublayers).count == 7)
        #expect(DynamicIslandAudioBarsView.contentWidth <= DynamicIslandEqualizer.width)
    }

    @Test("Live spectrum snapshots drive the bar heights and capture stops with the window")
    func liveSnapshotDrivesBars() throws {
        let view = DynamicIslandAudioBarsView(frame: CGRect(x: 0, y: 0, width: DynamicIslandEqualizer.width, height: DynamicIslandLayout.indicatorSize))
        let fake = FakeAudioSpectrumTap()
        let levels = AudioSpectrumLevels(values: [0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9])
        fake.snapshot = AudioSpectrumState(levels: levels, hasObservedAudio: true, publishCount: 1)
        view.captureFactory = { fake }
        view.hasCapturePermission = { true }
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: DynamicIslandEqualizer.width, height: DynamicIslandLayout.indicatorSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.contentView = view
        let layers = try #require(view.layer?.sublayers)
        #expect(fake.startCount == 1)
        for (index, layer) in layers.enumerated() {
            #expect(abs(layer.bounds.height - DynamicIslandLayout.indicatorSize * CGFloat(levels[index])) < 0.01)
        }
        window.contentView = nil
        #expect(fake.stopCount == 1)
    }

    @Test("Without capture permission the bars use their Core Animation fallback")
    func permissionDeniedUsesFallback() throws {
        let view = DynamicIslandAudioBarsView(frame: CGRect(x: 0, y: 0, width: DynamicIslandEqualizer.width, height: DynamicIslandLayout.indicatorSize))
        let fake = FakeAudioSpectrumTap()
        view.captureFactory = { fake }
        view.hasCapturePermission = { false }
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: DynamicIslandEqualizer.width, height: DynamicIslandLayout.indicatorSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.contentView = view
        let layers = try #require(view.layer?.sublayers)
        #expect(fake.startCount == 0)
        #expect(layers.allSatisfy { !($0.animationKeys() ?? []).isEmpty })
        window.contentView = nil
    }

    @Test("Every equalizer skin exposes seven live bands in its own layers", arguments: DynamicIslandEqualizerSkin.allCases)
    func everySkinUsesSevenBands(skin: DynamicIslandEqualizerSkin) {
        let renderer = DynamicIslandLiveEqualizerRenderer(
            bounds: CGRect(x: 0, y: 0, width: DynamicIslandEqualizer.width, height: DynamicIslandLayout.indicatorSize),
            accent: CGColor(red: 1, green: 0.2, blue: 0.4, alpha: 1),
            skin: skin
        )
        renderer.render(AudioSpectrumLevels(values: [0.2, 0.35, 0.5, 0.65, 0.8, 0.95, 1]))
        let expectedLayerCount = switch skin {
        case .classicBars, .spectrum, .mirror, .dots: 7
        case .pulseRing: 9
        case .ledSegments: 28
        case .vuNeedle: 11
        case .tubeGlow: 8
        case .wave: 1
        case .oscilloscope: 2
        }
        #expect(renderer.layers.count == expectedLayerCount)
    }

    @Test("LED segments light all seven live columns")
    func ledSegmentsRenderSevenColumns() {
        let renderer = DynamicIslandLiveEqualizerRenderer(
            bounds: CGRect(x: 0, y: 0, width: DynamicIslandEqualizer.width, height: DynamicIslandLayout.indicatorSize),
            accent: CGColor(red: 1, green: 0.2, blue: 0.4, alpha: 1),
            skin: .ledSegments
        )
        renderer.render(AudioSpectrumLevels(values: [1, 1, 1, 0.5, 0.5, 0.5, 0.2]))
        let cells = renderer.layers
        #expect(cells.count == 28)
        #expect(cells[0 ..< 4].allSatisfy { $0.opacity == 1 })
        #expect(cells[4 ..< 8].allSatisfy { $0.opacity == 1 })
        #expect(cells[24].opacity == 1)
        #expect(cells[25 ..< 28].allSatisfy { $0.opacity == 0.18 })
    }
}
