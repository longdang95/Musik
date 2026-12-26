import CoreGraphics
import Foundation

enum WinampVisualizerFallback {
    static let duration = DynamicIslandEqualizerLevels.loopDuration
    private static let imagesPerLevel = 3

    static func loop(colors: [SkinColor], mode: WinampVisualizerMode) -> [CGImage] {
        var renderer = WinampVisualizerRenderer(colors: colors, mode: mode)
        let states = self.states
        _ = states.map { renderer.image(for: $0) }
        return states.compactMap { renderer.image(for: $0) }
    }

    static func still(colors: [SkinColor], mode: WinampVisualizerMode) -> CGImage? {
        var renderer = WinampVisualizerRenderer(colors: colors, mode: mode)
        return renderer.image(for: AudioSpectrumState(levels: .still(count: WinampVisualizerRenderer.bandCount), waveform: self.waveform(at: 0)))
    }

    private static var states: [AudioSpectrumState] {
        let bands = (0 ..< WinampVisualizerRenderer.bandCount).map(DynamicIslandEqualizerLevels.keyframes)
        let count = DynamicIslandEqualizerLevels.frameCount * self.imagesPerLevel
        return (0 ..< count).map { index in
            let (frame, step) = index.quotientAndRemainder(dividingBy: self.imagesPerLevel)
            let fraction = Double(step) / Double(self.imagesPerLevel)
            let levels = bands.map { Float($0[frame] + ($0[frame + 1] - $0[frame]) * fraction) }
            return AudioSpectrumState(levels: AudioSpectrumLevels(values: levels), waveform: self.waveform(at: Double(index) / Double(count)))
        }
    }

    private static func waveform(at progress: Double) -> AudioWaveform {
        var waveform = AudioWaveform()
        for index in 0 ..< AudioWaveform.count {
            let position = Double(index) / Double(AudioWaveform.count)
            let slow = sin(2 * .pi * (position * 2.5 + progress * 2)) * (0.45 + 0.2 * sin(2 * .pi * progress))
            let fast = sin(2 * .pi * (position * 8 - progress * 5)) * 0.25
            waveform[index] = Float(slow + fast)
        }
        return waveform
    }
}
