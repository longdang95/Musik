import Foundation

struct AudioSpectrumLevels: Equatable, Sendable {
    static let bandCount = 7
    static let minimum = Float(DynamicIslandEqualizerLevels.floor)
    static let silent = AudioSpectrumLevels(bands: SIMD8<Float>(repeating: minimum))

    private var bands: SIMD8<Float>

    init(bands: SIMD8<Float> = .zero) {
        self.bands = bands
    }

    init(values: [Float]) {
        var bands = SIMD8<Float>.zero
        for (index, value) in values.prefix(Self.bandCount).enumerated() {
            bands[index] = value
        }
        self.bands = bands
    }

    subscript(index: Int) -> Float {
        get {
            precondition((0 ..< Self.bandCount).contains(index), "Spectrum band index out of range")
            return self.bands[index]
        }
        set {
            precondition((0 ..< Self.bandCount).contains(index), "Spectrum band index out of range")
            self.bands[index] = newValue
        }
    }

    func interpolating(toward other: AudioSpectrumLevels, factor: Float) -> AudioSpectrumLevels {
        let clamped = min(max(factor, 0), 1)
        return AudioSpectrumLevels(bands: self.bands + (other.bands - self.bands) * clamped)
    }
}
