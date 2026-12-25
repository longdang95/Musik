import Foundation

enum DynamicIslandEqualizerLevels {
    static let floor = Double(AudioSpectrumLevels.minimum)
    static let frameCount = 24
    static let frameDuration: TimeInterval = 0.1
    private static let speedCount = 7

    static var loopDuration: TimeInterval {
        Double(frameCount) * frameDuration
    }

    static func keyframes(band: Int) -> [Double] {
        let frames = (0 ..< Self.frameCount).map { Self.level(band: band, at: Double($0) * Self.frameDuration) }
        return frames + frames.prefix(1)
    }

    private static func level(band: Int, at time: TimeInterval) -> Double {
        let speed = Double(band % Self.speedCount)
        let phase = Double(band)
        let slow = sin(time * (5.1 + speed * 1.3) + phase * 1.7)
        let fast = sin(time * (11.3 + speed * 2.1) + phase * 0.9)
        let mixed = (slow * 0.65 + fast * 0.35 + 1) / 2
        return Self.floor + (1 - Self.floor) * min(max(mixed, 0), 1)
    }
}
