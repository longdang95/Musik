import CoreGraphics

struct WinampSlider {
    let track: WinampSprite
    let thumb: WinampSprite
    let travel: CGFloat
    let value: Double
    let change: (Double) -> Void

    var thumbAtValue: WinampSprite {
        self.thumb.moved(x: (self.travel * self.value).rounded())
    }

    func grip(at x: CGFloat) -> CGFloat? {
        let offset = x - self.thumb.frame.minX - self.travel * self.value
        return (0 ..< self.thumb.frame.width).contains(offset) ? offset : nil
    }

    func move(to x: CGFloat, grip: CGFloat?) {
        self.change(Self.clamp((x - (grip ?? self.thumb.frame.width / 2) - self.thumb.frame.minX) / self.travel))
    }

    func adjust(by delta: Double) {
        self.change(Self.clamp(self.value + delta))
    }

    private static func clamp(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }
}
