import CoreGraphics

struct WinampScrollGeometry: Equatable {
    enum Part: Equatable {
        case backArrow, forwardArrow, thumb, pageBack, pageForward
    }

    static let width: CGFloat = 14
    static let arrowLength: CGFloat = 14
    static let thumbLength: CGFloat = 28
    private static let lineStep: CGFloat = 40

    var length: CGFloat = 0
    var visibleLength: CGFloat = 0
    var contentLength: CGFloat = 0
    var offset: CGFloat = 0

    var range: CGFloat {
        max(self.contentLength - self.visibleLength, 0)
    }

    var canScroll: Bool {
        self.range >= 1
    }

    var fraction: CGFloat {
        self.canScroll ? min(max(self.offset / self.range, 0), 1) : 0
    }

    var thumbStart: CGFloat {
        Self.arrowLength + (self.fraction * self.thumbTravel).rounded()
    }

    var showsThumb: Bool {
        self.canScroll && self.thumbTravel > 0
    }

    func part(at position: CGFloat) -> Part? {
        guard (0 ..< self.length).contains(position) else { return nil }
        if position < Self.arrowLength {
            return .backArrow
        }
        if position >= self.length - Self.arrowLength {
            return .forwardArrow
        }
        guard self.showsThumb else { return nil }
        if position < self.thumbStart {
            return .pageBack
        }
        return position < self.thumbStart + Self.thumbLength ? .thumb : .pageForward
    }

    func offset(forThumbStart start: CGFloat) -> CGFloat {
        guard self.thumbTravel > 0 else { return self.offset }
        return min(max((start - Self.arrowLength) / self.thumbTravel, 0), 1) * self.range
    }

    func offset(after part: Part) -> CGFloat {
        let page = max(self.visibleLength - Self.lineStep, Self.lineStep)
        let step: CGFloat = switch part {
        case .backArrow: -Self.lineStep
        case .forwardArrow: Self.lineStep
        case .pageBack: -page
        case .pageForward: page
        case .thumb: 0
        }
        return min(max(self.offset + step, 0), self.range)
    }

    private var thumbTravel: CGFloat {
        max(self.length - 2 * Self.arrowLength - Self.thumbLength, 0)
    }
}
