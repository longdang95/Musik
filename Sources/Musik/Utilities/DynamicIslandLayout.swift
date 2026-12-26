import AppKit

struct DynamicIslandDisplay: Equatable {
    let frame: CGRect
    let menuBarHeight: CGFloat
    var notchWidth: CGFloat = 0
    let isBuiltIn: Bool

    static func preferred(in displays: [DynamicIslandDisplay]) -> DynamicIslandDisplay? {
        let external = displays.filter { !$0.isBuiltIn }
        return (external.isEmpty ? displays : external).max { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
    }
}

struct DynamicIslandLayout: Equatable {
    static let captionFontSize: CGFloat = 11
    static let captionInset: CGFloat = 31
    static let indicatorSize: CGFloat = 12
    static let indicatorInset: CGFloat = 11
    private static let indicatorGap: CGFloat = 4

    private static let defaultMenuBarHeight: CGFloat = 24
    private static let minimumCompactWidth: CGFloat = 240
    private static let notchWingWidth: CGFloat = 36
    private static let playerSize = CGSize(width: 380, height: 144)
    private static let shadowMargin: CGFloat = 32
    private static let screenEdgeOverlap: CGFloat = 1

    let compactTopInset: CGFloat
    let expandedTopInset: CGFloat
    let notchSize: CGSize
    let compactSize: CGSize
    let expandedSize: CGSize
    let panelFrame: CGRect

    init(display: DynamicIslandDisplay) {
        let barHeight = display.menuBarHeight > 0 ? display.menuBarHeight : Self.defaultMenuBarHeight
        if display.notchWidth > 0 {
            self.compactTopInset = Self.screenEdgeOverlap
            self.expandedTopInset = Self.screenEdgeOverlap
            self.notchSize = CGSize(width: display.notchWidth, height: barHeight)
            self.compactSize = CGSize(width: display.notchWidth + 2 * Self.notchWingWidth, height: barHeight)
        } else {
            self.compactTopInset = Self.screenEdgeOverlap + 1
            self.expandedTopInset = Self.screenEdgeOverlap + 6
            self.notchSize = .zero
            self.compactSize = CGSize(width: Self.minimumCompactWidth, height: barHeight - 2)
        }
        self.expandedSize = CGSize(width: Self.playerSize.width, height: Self.playerSize.height + self.notchSize.height)
        let panelSize = CGSize(
            width: self.expandedSize.width + 2 * Self.shadowMargin,
            height: self.expandedTopInset + self.expandedSize.height + Self.shadowMargin
        )
        self.panelFrame = CGRect(
            origin: CGPoint(x: display.frame.midX - panelSize.width / 2, y: display.frame.maxY + Self.screenEdgeOverlap - panelSize.height),
            size: panelSize
        )
    }

    var hasNotch: Bool {
        self.notchSize != .zero
    }

    static func captionFont(size: CGFloat, design: NSFontDescriptor.SystemDesign) -> NSFont {
        let font = NSFont.systemFont(ofSize: size, weight: .medium)
        return font.fontDescriptor.withDesign(design).flatMap { NSFont(descriptor: $0, size: size) } ?? font
    }

    func openSize(compactWidth: CGFloat) -> CGSize {
        CGSize(width: max(self.expandedSize.width, compactWidth), height: self.expandedSize.height)
    }

    static func trailingInset(indicatorWidth: CGFloat) -> CGFloat {
        max(self.captionInset, self.indicatorInset + indicatorWidth + self.indicatorGap)
    }

    func compactWidth(
        fitting captions: [String],
        font: NSFont = Self.captionFont(size: Self.captionFontSize, design: .default),
        indicatorWidth: CGFloat = 0
    ) -> CGFloat {
        let trailingInset = Self.trailingInset(indicatorWidth: indicatorWidth)
        guard !self.hasNotch else { return self.notchSize.width + 2 * max(Self.notchWingWidth, trailingInset) }
        let longest = captions.map { ($0 as NSString).size(withAttributes: [.font: font]).width.rounded(.up) }.max() ?? 0
        return min(max(longest + Self.captionInset + trailingInset, self.compactSize.width), self.expandedSize.width)
    }
}
