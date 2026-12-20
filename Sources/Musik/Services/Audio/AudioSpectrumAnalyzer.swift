import Accelerate
import Foundation

final class AudioSpectrumAnalyzer {
    static let fftSize = 1024
    static let hopSize = fftSize / 2
    static let minimumFrequency: Float = 50
    static let maximumFrequency: Float = 12000
    static let floorDB: Float = -64
    static let ceilingDB: Float = -10
    static let tiltDBPerOctave: Float = 2.5
    static let referenceFrequency: Float = 200
    static let attack: Float = 0.65
    static let release: Float = 0.14

    private let setup: vDSP_DFT_Setup
    private let window: [Float]
    private let bandRanges: [ClosedRange<Int>]
    private let bandTilt: [Float]
    private var ring: [Float]
    private var writeIndex = 0
    private var framesSinceAnalysis = 0
    private var inputReal: [Float]
    private var inputImag: [Float]
    private var outputReal: [Float]
    private var outputImag: [Float]
    private(set) var levels = AudioSpectrumLevels.silent

    init(sampleRate: Float) {
        guard let setup = vDSP_DFT_zrop_CreateSetup(nil, vDSP_Length(Self.fftSize), .FORWARD) else {
            fatalError("Unable to create the spectrum FFT setup")
        }
        self.setup = setup
        let half = Self.fftSize / 2
        let rate = max(sampleRate, 1)
        self.window = (0 ..< Self.fftSize).map { 0.5 * (1 - cosf(2 * .pi * Float($0) / Float(Self.fftSize - 1))) }
        self.bandRanges = Self.makeBandRanges(sampleRate: rate)
        self.bandTilt = Self.makeBandTilt()
        self.ring = [Float](repeating: 0, count: Self.fftSize)
        self.inputReal = [Float](repeating: 0, count: half)
        self.inputImag = [Float](repeating: 0, count: half)
        self.outputReal = [Float](repeating: 0, count: half)
        self.outputImag = [Float](repeating: 0, count: half)
    }

    deinit {
        vDSP_DFT_DestroySetup(self.setup)
    }

    @discardableResult
    func push(left: UnsafePointer<Float>, right: UnsafePointer<Float>?, frameCount: Int) -> Bool {
        guard frameCount > 0 else { return false }
        var produced = false
        for frame in 0 ..< frameCount {
            let sample: Float = if let right {
                (left[frame] + right[frame]) * 0.5
            } else {
                left[frame]
            }
            self.ring[self.writeIndex] = sample.isFinite ? sample : 0
            self.writeIndex = (self.writeIndex + 1) % Self.fftSize
            self.framesSinceAnalysis += 1
            if self.framesSinceAnalysis >= Self.hopSize {
                self.framesSinceAnalysis = 0
                self.analyze()
                produced = true
            }
        }
        return produced
    }

    private func analyze() {
        let half = Self.fftSize / 2
        let start = self.writeIndex
        for index in 0 ..< half {
            let even = (start + index * 2) % Self.fftSize
            let odd = (start + index * 2 + 1) % Self.fftSize
            self.inputReal[index] = self.ring[even] * self.window[index * 2]
            self.inputImag[index] = self.ring[odd] * self.window[index * 2 + 1]
        }
        vDSP_DFT_Execute(self.setup, self.inputReal, self.inputImag, &self.outputReal, &self.outputImag)
        for band in 0 ..< AudioSpectrumLevels.bandCount {
            let target = self.targetLevel(forBand: band)
            let current = self.levels[band]
            let coefficient = target > current ? Self.attack : Self.release
            self.levels[band] = current + (target - current) * coefficient
        }
    }

    private func targetLevel(forBand band: Int) -> Float {
        let range = self.bandRanges[band]
        var power: Float = 0
        for bin in range {
            power += self.outputReal[bin] * self.outputReal[bin] + self.outputImag[bin] * self.outputImag[bin]
        }
        let magnitude = sqrtf(power / Float(range.count)) / (Float(Self.fftSize) * 0.5)
        let decibels = 20 * log10f(max(magnitude, 0.0000001)) + self.bandTilt[band]
        let normalized = (decibels - Self.floorDB) / (Self.ceilingDB - Self.floorDB)
        let clamped = min(max(normalized, 0), 1)
        return AudioSpectrumLevels.minimum + (1 - AudioSpectrumLevels.minimum) * clamped
    }

    private static func makeBandRanges(sampleRate: Float) -> [ClosedRange<Int>] {
        let binWidth = sampleRate / Float(Self.fftSize)
        let highest = min(Self.maximumFrequency, sampleRate * 0.45)
        let ratio = max(highest / Self.minimumFrequency, 1)
        return (0 ..< AudioSpectrumLevels.bandCount).map { band in
            let fraction = Float(band) / Float(AudioSpectrumLevels.bandCount)
            let nextFraction = Float(band + 1) / Float(AudioSpectrumLevels.bandCount)
            let low = Self.minimumFrequency * powf(ratio, fraction)
            let high = Self.minimumFrequency * powf(ratio, nextFraction)
            let lowBin = max(1, Int((low / binWidth).rounded()))
            let highBin = min(Self.fftSize / 2 - 1, max(lowBin, Int((high / binWidth).rounded()) - 1))
            return lowBin ... highBin
        }
    }

    private static func makeBandTilt() -> [Float] {
        let ratio = Self.maximumFrequency / Self.minimumFrequency
        return (0 ..< AudioSpectrumLevels.bandCount).map { band in
            let fraction = (Float(band) + 0.5) / Float(AudioSpectrumLevels.bandCount)
            let center = Self.minimumFrequency * powf(ratio, fraction)
            return Self.tiltDBPerOctave * log2f(center / Self.referenceFrequency)
        }
    }
}
