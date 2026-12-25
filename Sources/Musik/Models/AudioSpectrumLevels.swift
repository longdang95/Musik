import Foundation

struct AudioSpectrumLevels: Equatable, Sendable {
    static let minimum: Float = 0.15
    private static let stillShape: [Float] = [0.34, 0.62, 0.88, 0.52, 0.74, 0.45, 0.3]

    let count: Int
    private var bands: SIMD32<Float>

    private init(count: Int, bands: SIMD32<Float>) {
        self.count = count
        self.bands = bands
    }

    init(values: [Float]) {
        self.init(count: min(values.count, SIMD32<Float>.scalarCount), bands: .zero)
        for index in 0 ..< self.count {
            self.bands[index] = values[index]
        }
    }

    static func silent(count: Int) -> AudioSpectrumLevels {
        AudioSpectrumLevels(count: count, bands: SIMD32(repeating: self.minimum))
    }

    static func still(count: Int) -> AudioSpectrumLevels {
        AudioSpectrumLevels(values: (0 ..< count).map { band in
            let position = Float(band) / Float(max(count - 1, 1)) * Float(self.stillShape.count - 1)
            let lower = min(Int(position), self.stillShape.count - 2)
            return self.stillShape[lower] + (self.stillShape[lower + 1] - self.stillShape[lower]) * (position - Float(lower))
        })
    }

    var isSilent: Bool {
        (0 ..< self.count).allSatisfy { self.bands[$0] <= Self.minimum + 0.001 }
    }

    subscript(index: Int) -> Float {
        get {
            precondition((0 ..< self.count).contains(index), "Spectrum band index out of range")
            return self.bands[index]
        }
        set {
            precondition((0 ..< self.count).contains(index), "Spectrum band index out of range")
            self.bands[index] = newValue
        }
    }

    func interpolating(toward other: AudioSpectrumLevels, factor: Float) -> AudioSpectrumLevels {
        let clamped = min(max(factor, 0), 1)
        return AudioSpectrumLevels(count: other.count, bands: self.bands + (other.bands - self.bands) * clamped)
    }
}
