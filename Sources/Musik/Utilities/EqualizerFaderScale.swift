import CoreGraphics

enum EqualizerFaderScale {
    static let step: Float = 0.5

    static func gain(atY y: CGFloat, height: CGFloat) -> Float {
        guard height > 0 else { return 0 }
        let fromTop = Float(min(max(y / height, 0), 1))
        let raw = EQSettings.maxGainDB - fromTop * (EQSettings.maxGainDB - EQSettings.minGainDB)
        return (raw / Self.step).rounded() * Self.step
    }

    static func fraction(for gain: Float) -> CGFloat {
        CGFloat((Self.clamp(gain) - EQSettings.minGainDB) / (EQSettings.maxGainDB - EQSettings.minGainDB))
    }

    static func clamp(_ gain: Float) -> Float {
        min(max(gain, EQSettings.minGainDB), EQSettings.maxGainDB)
    }
}
