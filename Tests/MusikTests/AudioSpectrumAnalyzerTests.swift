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
    @Test("Classic bars show seven layers inside the island indicator width")
    func sevenBarsFitTheIndicator() {
        let view = DynamicIslandAudioBarsView(frame: CGRect(x: 0, y: 0, width: DynamicIslandEqualizer.width, height: DynamicIslandLayout.indicatorSize))
        #expect(DynamicIslandAudioBarsView.barCount == 7)
        #expect(view.barLayerCount == 7)
        #expect(DynamicIslandAudioBarsView.contentWidth <= DynamicIslandEqualizer.width)
    }
}
