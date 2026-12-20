import Foundation

struct AudioSpectrumLevels: Equatable, Sendable {
    static let bandCount = 7
    static let minimum: Float = 0.15
    static let silent = AudioSpectrumLevels(bands: SIMD8<Float>(repeating: minimum))

    var bands: SIMD8<Float>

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
        get { self.bands[index] }
        set { self.bands[index] = newValue }
    }

    func interpolating(toward other: AudioSpectrumLevels, factor: Float) -> AudioSpectrumLevels {
        let clamped = min(max(factor, 0), 1)
        return AudioSpectrumLevels(bands: self.bands + (other.bands - self.bands) * clamped)
    }
}
