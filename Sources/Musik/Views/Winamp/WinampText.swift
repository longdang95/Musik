import AppKit
import SwiftUI

struct WinampText: NSViewRepresentable {
    let lettering: WinampLettering
    let scale: CGFloat
    var scrolls = false

    func makeNSView(context _: Context) -> WinampTextView {
        WinampTextView()
    }

    func updateNSView(_ view: WinampTextView, context: Context) {
        view.configuration = WinampTextView.Configuration(
            lettering: self.lettering,
            scale: self.scale,
            scrolls: self.scrolls && !context.environment.accessibilityReduceMotion
        )
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView _: WinampTextView, context _: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions()
    }
}

final class WinampTextView: NSView {
    struct Configuration: Equatable {
        let lettering: WinampLettering
        let scale: CGFloat
        let scrolls: Bool
    }

    static let scrollAnimationKey = "winampTextScroll"

    private static let restDuration: TimeInterval = 1.5
    private static let pixelsPerSecond = 20
    private static let gap = 25

    private let scrollLayer = CALayer()
    private var copies: [CALayer] = []
    private var isRightToLeft = false
    private var textWidth: CGFloat = 0
    private var travel: Int?

    var configuration: Configuration? {
        didSet {
            guard self.configuration != oldValue else { return }
            self.rebuildCopies()
            self.restart()
        }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        self.wantsLayer = true
        self.layer?.masksToBounds = true
        self.scrollLayer.anchorPoint = .zero
        self.layer?.addSublayer(self.scrollLayer)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        self.restart()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        self.needsLayout = true
    }

    override func layout() {
        super.layout()
        guard let scale = self.configuration?.scale, let textSize = self.copies.first.map({ CGSize(width: self.textWidth, height: $0.bounds.height) }) else { return }
        let isCut = self.configuration?.scrolls == false && self.configuration?.lettering.metrics.usesSkinFont == false
        let overflows = textSize.width > self.bounds.width && !isCut
        let step = Int((textSize.width / scale).rounded(.up)) + Self.gap
        let direction: CGFloat = self.isRightToLeft ? -1 : 1
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let start = overflows && self.isRightToLeft ? self.bounds.width - textSize.width : 0
        let bottom = ((self.bounds.height - textSize.height) / 2 / scale).rounded() * scale
        for (index, copy) in self.copies.enumerated() {
            copy.bounds.size.width = isCut ? min(textSize.width, self.bounds.width) : textSize.width
            copy.position = CGPoint(x: start + direction * CGFloat(index * step) * scale, y: bottom)
            copy.contentsScale = self.window?.backingScaleFactor ?? 2
            copy.isHidden = index > 0 && !overflows
        }
        self.scroll(by: overflows && self.configuration?.scrolls == true ? step : nil, pixel: -direction * scale)
    }

    private func restart() {
        self.travel = nil
        self.scrollLayer.removeAnimation(forKey: Self.scrollAnimationKey)
        self.needsLayout = true
    }

    private func scroll(by travel: Int?, pixel: CGFloat) {
        guard travel != self.travel else { return }
        self.travel = travel
        self.scrollLayer.removeAnimation(forKey: Self.scrollAnimationKey)
        guard let travel, self.window != nil else { return }
        let duration = Self.restDuration + TimeInterval(travel) / TimeInterval(Self.pixelsPerSecond)
        let stepTimes = (0 ..< travel).map { Self.restDuration + TimeInterval($0) / TimeInterval(Self.pixelsPerSecond) }
        let animation = CAKeyframeAnimation(keyPath: "transform.translation.x")
        animation.calculationMode = .discrete
        animation.values = (0 ... travel).map { CGFloat($0) * pixel }
        animation.keyTimes = ([0] + stepTimes + [duration]).map { NSNumber(value: $0 / duration) }
        animation.duration = duration
        animation.repeatCount = .infinity
        self.scrollLayer.add(animation, forKey: Self.scrollAnimationKey)
    }

    private func rebuildCopies() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        self.copies.forEach { $0.removeFromSuperlayer() }
        self.isRightToLeft = false
        self.copies = (0 ..< 2).compactMap { _ in self.configuration.flatMap(self.makeCopy) }
        self.textWidth = self.copies.first?.bounds.width ?? 0
        for copy in self.copies {
            copy.anchorPoint = .zero
            self.scrollLayer.addSublayer(copy)
        }
    }

    private func makeCopy(_ configuration: Configuration) -> CALayer? {
        switch configuration.lettering.font {
        case let .skin(font, tint):
            guard let image = font.draw(configuration.lettering.text, tint: tint) else { return nil }
            let layer = CALayer()
            layer.contents = image
            layer.magnificationFilter = .nearest
            layer.bounds.size = CGSize(width: CGFloat(image.width) * configuration.scale, height: CGFloat(image.height) * configuration.scale)
            return layer
        case let .system(color):
            return self.makeSystemCopy(configuration.lettering, color: color, scale: configuration.scale)
        }
    }

    private func makeSystemCopy(_ lettering: WinampLettering, color: SkinColor, scale: CGFloat) -> CALayer {
        let line = NSAttributedString(string: lettering.text.split(whereSeparator: \.isNewline).joined(separator: " "), attributes: [
            .font: lettering.metrics.font(scale: scale),
            .foregroundColor: NSColor(cgColor: color.cgColor) ?? .labelColor,
        ])
        let size = line.size()
        self.isRightToLeft = CTLineGetOffsetForStringIndex(CTLineCreateWithAttributedString(line), 0, nil) > size.width / 2
        let layer = CATextLayer()
        layer.string = line
        layer.truncationMode = lettering.metrics.usesSkinFont ? .none : .end
        layer.bounds.size = CGSize(width: size.width.rounded(.up), height: size.height.rounded(.up))
        return layer
    }
}
