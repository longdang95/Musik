import CoreGraphics
import Foundation

struct WinampVisualizerRenderer {
    static let columns = 76
    static let rows = 16
    static let bandCount = 19
    private static let peakAcceleration: Float = 0.02

    let mode: WinampVisualizerMode
    private let colors: [SkinColor]
    private let background: [SkinColor]
    private var peaks = [Float](repeating: 0, count: Self.bandCount)
    private var peakSpeeds = [Float](repeating: 0, count: Self.bandCount)

    init(colors: [SkinColor], mode: WinampVisualizerMode) {
        self.colors = colors
        self.mode = mode
        self.background = (0 ..< Self.rows * Self.columns).map { index in
            let isDot = (index / Self.columns) % 2 == 1 && (index % Self.columns) % 2 == 0
            return colors[isDot ? 1 : 0]
        }
    }

    mutating func image(for state: AudioSpectrumState) -> CGImage? {
        var pixels = self.background
        switch self.mode {
        case .spectrum: self.drawBars(state.levels, in: &pixels)
        case .oscilloscope: self.drawWave(state.waveform, in: &pixels)
        case .off: return nil
        }
        return Self.image(pixels)
    }

    private mutating func drawBars(_ levels: AudioSpectrumLevels, in pixels: inout [SkinColor]) {
        for band in 0 ..< min(levels.count, Self.bandCount) {
            let level = (levels[band] - AudioSpectrumLevels.minimum) / (1 - AudioSpectrumLevels.minimum)
            let height = Int((level * Float(Self.rows)).rounded()).clamped(to: 0 ... Self.rows)
            self.movePeak(of: band, above: Float(height))
            for column in band * 4 ..< band * 4 + 3 {
                for row in Self.rows - height ..< Self.rows {
                    pixels[row * Self.columns + column] = self.colors[2 + row]
                }
                let peak = Int(self.peaks[band].rounded())
                if peak > 0 {
                    pixels[(Self.rows - peak) * Self.columns + column] = self.colors[23]
                }
            }
        }
    }

    private mutating func movePeak(of band: Int, above height: Float) {
        self.peakSpeeds[band] += Self.peakAcceleration
        self.peaks[band] -= self.peakSpeeds[band]
        if self.peaks[band] <= height {
            self.peaks[band] = height
            self.peakSpeeds[band] = 0
        }
    }

    private func drawWave(_ waveform: AudioWaveform, in pixels: inout [SkinColor]) {
        var previous: Int?
        for column in 0 ..< min(AudioWaveform.count, Self.columns) {
            let offset = Int((waveform[column] * Float(Self.rows / 2)).rounded())
            let row = (Self.rows / 2 - 1 - offset).clamped(to: 0 ... Self.rows - 1)
            let color = self.colors[18 + (row > 6 ? (row - 6) / 2 : (7 - row) / 2)]
            for filled in min(row, previous ?? row) ... max(row, previous ?? row) {
                pixels[filled * Self.columns + column] = color
            }
            previous = row
        }
    }

    private static func image(_ pixels: [SkinColor]) -> CGImage? {
        let bytes = Data(pixels.flatMap { [$0.red, $0.green, $0.blue] })
        guard let provider = CGDataProvider(data: bytes as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(
            width: self.columns, height: self.rows, bitsPerComponent: 8, bitsPerPixel: 24, bytesPerRow: self.columns * 3,
            space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )
    }
}
