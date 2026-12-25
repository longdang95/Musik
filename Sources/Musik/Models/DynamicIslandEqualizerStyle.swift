import CoreGraphics

struct DynamicIslandEqualizerStyle: Equatable, Sendable {
    static let barCounts = 10 ... 30
    static let barWidth: CGFloat = 1.4
    static let barSpacing: CGFloat = 1
    private static let fixedBandCount = 7
    private static let fixedWidth: CGFloat = 16

    var skin = DynamicIslandEqualizerSkin.classicBars
    var barCount = Self.barCounts.lowerBound

    var bandCount: Int {
        self.skin.hasBars ? self.barCount : Self.fixedBandCount
    }

    var width: CGFloat {
        guard self.skin.hasBars else { return Self.fixedWidth }
        return CGFloat(self.barCount) * (Self.barWidth + Self.barSpacing) - Self.barSpacing
    }
}

extension CGRect {
    func barMinX(_ index: Int, of count: Int, width: CGFloat = DynamicIslandEqualizerStyle.barWidth) -> CGFloat {
        self.minX + CGFloat(index) * (self.width - width) / CGFloat(max(count - 1, 1))
    }
}
