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

    private static func levels(for samples: [Float], bandCount: Int = 7) -> AudioSpectrumLevels {
        let analyzer = AudioSpectrumAnalyzer(sampleRate: Self.sampleRate, bandCount: bandCount)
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

    @Test("A tone peaks at its own place in the spectrum at every bar count", arguments: [(10, 5), (20, 10), (30, 16)])
    func toneFollowsBandCount(bandCount: Int, expectedBand: Int) {
        let levels = Self.levels(for: Self.sine(1000), bandCount: bandCount)
        #expect(levels.count == bandCount)
        #expect((0 ..< bandCount).max { levels[$0] < levels[$1] } == expectedBand)
        #expect(levels[0] < 0.25)
        #expect(levels[bandCount - 1] < 0.25)
    }

    @Test("With thirty bars the narrow bass bands still move separately")
    func bassBandsDiffer() {
        let samples = zip(Self.sine(60, amplitude: 0.05), Self.sine(170, amplitude: 0.01)).map { $0 + $1 }
        let levels = Self.levels(for: samples, bandCount: 30)
        #expect(Set((0 ..< 8).map { levels[$0] }).count == 8)
    }

    @Test("Silence returns every band to the minimum level", arguments: [7, 30])
    func silenceStaysAtMinimum(bandCount: Int) {
        let levels = Self.levels(for: [Float](repeating: 0, count: Int(Self.sampleRate * 0.2)), bandCount: bandCount)
        #expect(levels.isSilent)
        for band in 0 ..< bandCount {
            #expect(levels[band] == AudioSpectrumLevels.minimum)
        }
    }

    @Test("The waveform holds the most recent samples, oldest first")
    func waveformFollowsSamples() {
        let analyzer = AudioSpectrumAnalyzer(sampleRate: Self.sampleRate, bandCount: 19)
        let ramp = (0 ..< 2048).map { Float($0) / 2048 }
        ramp.withUnsafeBufferPointer { buffer in
            guard let base = buffer.baseAddress else { return }
            _ = analyzer.push(left: base, right: nil, frameCount: buffer.count)
        }
        #expect(analyzer.waveform[0] == 1440.0 / 2048)
        #expect(analyzer.waveform[1] == 1448.0 / 2048)
        #expect(analyzer.waveform[75] == 2040.0 / 2048)
    }

    @Test("Published levels stay within the drawable range and track sound appearing and fading")
    func levelsStayInRange() {
        let analyzer = AudioSpectrumAnalyzer(sampleRate: Self.sampleRate, bandCount: 7)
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
        #expect((0 ..< 7).allSatisfy { (AudioSpectrumLevels.minimum ... 1).contains(analyzer.levels[$0]) })
    }
}

@MainActor
@Suite("Dynamic Island equalizer indicator")
struct DynamicIslandAudioBarsTests {
    private final class FakeAudioSpectrumTap: AudioSpectrumCapturing {
        var snapshot: AudioSpectrumState
        private(set) var startCount = 0
        private(set) var stopCount = 0

        init(levels: AudioSpectrumLevels) {
            self.snapshot = AudioSpectrumState(levels: levels)
        }

        func start() throws(EqualizerAudioEngine.StartFailure) {
            self.startCount += 1
        }

        func stop() {
            self.stopCount += 1
        }
    }

    private static func frame(_ style: DynamicIslandEqualizerStyle) -> CGRect {
        CGRect(x: 0, y: 0, width: style.width, height: DynamicIslandLayout.indicatorSize)
    }

    private static func window(showing view: NSView) -> NSWindow {
        let window = NSWindow(contentRect: view.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = view
        return window
    }

    @Test("Bars keep their width and gap at every count, and fill the indicator exactly", arguments: [10, 17, 30])
    func barsFillTheIndicator(count: Int) throws {
        let style = DynamicIslandEqualizerStyle(barCount: count)
        let view = DynamicIslandAudioBarsView(frame: Self.frame(style))
        view.style = style
        let bars = try #require(view.layer?.sublayers)
        #expect(bars.count == count)
        #expect(bars.allSatisfy { abs($0.bounds.width - 1.4) < 0.001 })
        #expect(zip(bars, bars.dropFirst()).allSatisfy { abs($1.frame.minX - $0.frame.maxX - 1) < 0.001 })
        let last = try #require(bars.last)
        #expect(abs(last.frame.maxX - style.width) < 0.001)
    }

    @Test("Changing the bar count shows the new number of bars at once, then captures again for that count")
    func barCountChangeRestartsCapture() async throws {
        let view = DynamicIslandAudioBarsView(frame: Self.frame(DynamicIslandEqualizerStyle()))
        let fake = FakeAudioSpectrumTap(levels: .silent(count: 10))
        var requested: [Int] = []
        view.spectrum.captureFactory = {
            requested.append($0)
            return fake
        }
        view.spectrum.hasCapturePermission = { true }
        let window = Self.window(showing: view)
        #expect(requested == [10])

        view.style.skin = .mirror
        #expect(fake.stopCount == 0)
        view.style.barCount = 24
        #expect(fake.stopCount == 1)
        #expect(try #require(view.layer?.sublayers).count == 24)
        #expect(await eventually(timeout: .seconds(10)) { requested == [10, 24] })
        #expect(fake.startCount == 2)
        window.contentView = nil
    }

    @Test("Live spectrum snapshots drive the bar heights and capture stops with the window")
    func liveSnapshotDrivesBars() throws {
        let view = DynamicIslandAudioBarsView(frame: Self.frame(DynamicIslandEqualizerStyle()))
        let levels = AudioSpectrumLevels(values: [0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 0.7, 0.5, 0.3])
        let fake = FakeAudioSpectrumTap(levels: levels)
        fake.snapshot = AudioSpectrumState(levels: levels, hasObservedAudio: true, publishCount: 1)
        view.spectrum.captureFactory = { _ in fake }
        view.spectrum.hasCapturePermission = { true }
        let window = Self.window(showing: view)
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
        let view = DynamicIslandAudioBarsView(frame: Self.frame(DynamicIslandEqualizerStyle()))
        let fake = FakeAudioSpectrumTap(levels: .silent(count: 10))
        view.spectrum.captureFactory = { _ in fake }
        view.spectrum.hasCapturePermission = { false }
        let window = Self.window(showing: view)
        let layers = try #require(view.layer?.sublayers)
        #expect(fake.startCount == 0)
        #expect(layers.allSatisfy { !($0.animationKeys() ?? []).isEmpty })
        window.contentView = nil
    }

    @Test("Styles made of bars draw the chosen number of bands, and the others keep their own", arguments: DynamicIslandEqualizerSkin.allCases)
    func everySkinUsesItsBands(skin: DynamicIslandEqualizerSkin) {
        let style = DynamicIslandEqualizerStyle(skin: skin, barCount: 20)
        let renderer = Self.renderer(style)
        renderer.render(.still(count: style.bandCount))
        let expectedLayerCount = switch skin {
        case .classicBars, .spectrum, .mirror, .dots: 20
        case .ledSegments: 80
        case .tubeGlow: 21
        case .pulseRing: 9
        case .vuNeedle: 11
        case .wave: 1
        case .oscilloscope: 2
        }
        #expect(renderer.layers.count == expectedLayerCount)
        #expect(style.width == (skin.hasBars ? 47 : 16))
    }

    @Test("LED segments light every live column")
    func ledSegmentsRenderColumns() {
        let renderer = Self.renderer(DynamicIslandEqualizerStyle(skin: .ledSegments, barCount: 12))
        renderer.render(AudioSpectrumLevels(values: [Float](repeating: 1, count: 11) + [0.2]))
        let cells = renderer.layers
        #expect(cells.count == 48)
        #expect(cells[0 ..< 44].allSatisfy { $0.opacity == 1 })
        #expect(cells[44].opacity == 1)
        #expect(cells[45 ..< 48].allSatisfy { $0.opacity == 0.18 })
    }

    private static func renderer(_ style: DynamicIslandEqualizerStyle) -> DynamicIslandLiveEqualizerRenderer {
        DynamicIslandLiveEqualizerRenderer(
            bounds: self.frame(style), accent: CGColor(red: 1, green: 0.2, blue: 0.4, alpha: 1), style: style
        )
    }
}
