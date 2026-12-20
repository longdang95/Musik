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
        for band in 0 ..< AudioSpectrumLevels.bandCount {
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
        #expect(band != DynamicIslandEqualizerLevels.keyframes(band: 1))
    }

    @Test("Fallback animations use seven bands for every band-based skin")
    func fallbackBands() {
        let builder = DynamicIslandEqualizerLayers(
            bounds: CGRect(x: 0, y: 0, width: 16, height: 12),
            accent: CGColor(red: 1, green: 0.2, blue: 0.4, alpha: 1),
            animated: false
        )
        for skin in [DynamicIslandEqualizerSkin.classicBars, .spectrum, .mirror, .dots] {
            #expect(builder.make(skin).count == AudioSpectrumLevels.bandCount)
        }
        #expect(builder.make(.ledSegments).count == AudioSpectrumLevels.bandCount * 4)
    }
}
