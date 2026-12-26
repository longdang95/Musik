import QuartzCore
import Testing
@testable import Musik

@Suite("Dynamic Island equalizer skins")
struct DynamicIslandEqualizerSkinTests {
    @Test("Ten skins are offered, Classic Bars first and as the default, each with its own name")
    func catalogue() {
        #expect(DynamicIslandEqualizerSkin.allCases.count == 10)
        #expect(DynamicIslandEqualizerSkin.allCases.first == .classicBars)
        #expect(DynamicIslandAppearance().equalizerSkin == .classicBars)
        #expect(Set(DynamicIslandEqualizerSkin.allCases.map(\.displayName)).count == 10)
    }

    @Test("Four of the skins are vintage designs")
    func vintage() {
        #expect(DynamicIslandEqualizerSkin.allCases.filter(\.isVintage) == [.ledSegments, .vuNeedle, .tubeGlow, .oscilloscope])
    }

    @Test("Each band's keyframes stay within the drawable range and loop back to where they started")
    func keyframesLoop() {
        for band in 0 ..< DynamicIslandEqualizerStyle.barCounts.upperBound {
            let frames = DynamicIslandEqualizerLevels.keyframes(band: band)
            #expect(frames.count == DynamicIslandEqualizerLevels.frameCount + 1)
            #expect(frames.first == frames.last)
            #expect(frames.allSatisfy { (DynamicIslandEqualizerLevels.floor ... 1).contains($0) })
        }
    }

    @Test("Keyframes move within a band and differ between bands")
    func keyframesMove() {
        let band = DynamicIslandEqualizerLevels.keyframes(band: 0)
        #expect(Set(band).count > 4)
        let bands = (0 ..< DynamicIslandEqualizerStyle.barCounts.upperBound).map { DynamicIslandEqualizerLevels.keyframes(band: $0) }
        #expect(Set(bands).count == bands.count)
    }

    @Test("The Spectrum style spreads its rainbow once across any number of bars", arguments: [10, 30])
    func spectrumColors(count: Int) {
        let colors = DynamicIslandEqualizerPalette.spectrum(count: count)
        #expect(colors.count == count)
        #expect(colors.first == DynamicIslandEqualizerPalette.red)
        #expect(colors.last == DynamicIslandEqualizerPalette.violet)
        #expect(Set(colors).count == count)
    }

    @Test("Fallback animations use the chosen bar count for every style made of bars", arguments: [10, 30])
    func fallbackBands(count: Int) {
        let builder = DynamicIslandEqualizerLayers(
            bounds: CGRect(x: 0, y: 0, width: DynamicIslandEqualizerStyle(barCount: count).width, height: 12),
            accent: CGColor(red: 1, green: 0.2, blue: 0.4, alpha: 1),
            animated: false
        )
        for skin in [DynamicIslandEqualizerSkin.classicBars, .spectrum, .mirror, .dots] {
            #expect(builder.make(DynamicIslandEqualizerStyle(skin: skin, barCount: count)).count == count)
        }
        #expect(builder.make(DynamicIslandEqualizerStyle(skin: .ledSegments, barCount: count)).count == count * 4)
        #expect(builder.make(DynamicIslandEqualizerStyle(skin: .tubeGlow, barCount: count)).count == count + 1)
    }
}
