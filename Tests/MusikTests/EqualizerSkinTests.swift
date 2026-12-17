import Testing
@testable import Musik

@Suite("Equalizer skins")
struct EqualizerSkinTests {
    @Test("Ten skins are offered, Modern first, each with its own name")
    func catalogue() {
        #expect(EqualizerSkin.allCases.count == 10)
        #expect(EqualizerSkin.allCases.first == .modern)
        #expect(Set(EqualizerSkin.allCases.map(\.displayName)).count == 10)
    }

    @Test("Five of the skins are vintage designs")
    func vintage() {
        #expect(EqualizerSkin.allCases.filter(\.isVintage) == [.silverReceiver, .walnutConsole, .tubeAmp, .ledDeck, .vfdBlue])
    }

    @Test("Dragging a skin fader maps top to +12 dB and bottom to -12 dB in half-decibel steps")
    func faderDrag() {
        #expect(EqualizerFaderScale.gain(atY: 0, height: 200) == 12)
        #expect(EqualizerFaderScale.gain(atY: 200, height: 200) == -12)
        #expect(EqualizerFaderScale.gain(atY: 100, height: 200) == 0)
        #expect(EqualizerFaderScale.gain(atY: 50, height: 200) == 6)
        #expect(EqualizerFaderScale.gain(atY: 73, height: 200) == 3)
        #expect(EqualizerFaderScale.gain(atY: -40, height: 200) == 12)
        #expect(EqualizerFaderScale.gain(atY: 260, height: 200) == -12)
        #expect(EqualizerFaderScale.gain(atY: 10, height: 0) == 0)
    }

    @Test("A fader's cap sits at the bottom for -12 dB, centre for 0 dB, top for +12 dB")
    func faderPosition() {
        #expect(EqualizerFaderScale.fraction(for: -12) == 0)
        #expect(EqualizerFaderScale.fraction(for: 0) == 0.5)
        #expect(EqualizerFaderScale.fraction(for: 12) == 1)
        #expect(EqualizerFaderScale.fraction(for: 30) == 1)
    }
}
