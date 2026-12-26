import CoreGraphics

struct WinampSlider {
    let track: WinampSprite
    let thumb: WinampSprite
    let travel: CGFloat
    var isVertical = false
    var step = 0.05
    let value: Double
    let change: (Double) -> Void

    var thumbAtValue: WinampSprite {
        let distance = (self.travel * self.value).rounded()
        return self.isVertical ? self.thumb.moved(y: distance) : self.thumb.moved(x: distance)
    }

    func position(of point: CGPoint) -> CGFloat {
        self.isVertical ? point.y : point.x
    }

    func grip(at position: CGFloat) -> CGFloat? {
        let offset = position - self.start - self.travel * self.value
        return (0 ..< self.length).contains(offset) ? offset : nil
    }

    func move(to position: CGFloat, grip: CGFloat?) {
        self.change(Self.clamp((position - (grip ?? self.length / 2) - self.start) / self.travel))
    }

    func adjust(by delta: Double) {
        self.change(Self.clamp(self.value + delta))
    }

    private var start: CGFloat {
        self.isVertical ? self.thumb.frame.minY : self.thumb.frame.minX
    }

    private var length: CGFloat {
        self.isVertical ? self.thumb.frame.height : self.thumb.frame.width
    }

    private static func clamp(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }
}
