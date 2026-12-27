import CoreGraphics

struct WinampWindowColors: Hashable {
    struct List: Hashable {
        let background: SkinColor
        let text: SkinColor
        let secondaryText: SkinColor
        let currentText: SkinColor
        let selection: SkinColor
    }

    struct Header: Hashable {
        let background: SkinColor
        let text: SkinColor
        let topEdge: SkinColor
        let bottomEdge: SkinColor
    }

    private static let trackShade = 0.2
    private static let disabledFade = 0.5

    let list: List
    let header: Header
    let background: SkinColor
    let text: SkinColor
    let divider: SkinColor
    let scrollTrack: SkinColor
    private let button: SkinColor
    private let pressedButton: SkinColor
    private let disabledButton: SkinColor
    private let title: SkinColor
    private let inactiveTitle: SkinColor

    init(controls: CGImage?, frame: CGImage?, titleFont: WinampTitleFont?, currentText: SkinColor) {
        let source = Source(controls)
        self.list = List(source, currentText: currentText)
        self.header = Header(
            background: source.headerBackground, text: source.headerText.readable(on: source.headerBackground, ratio: 4.5),
            topEdge: source.headerTop, bottomEdge: source.headerBottom
        )
        self.background = source.windowBackground
        self.text = source.windowText.readable(on: source.windowBackground, ratio: 4.5)
        self.divider = source.divider
        self.scrollTrack = source.windowBackground.mixed(with: SkinColor(0x000000), by: Self.trackShade)

        let face = Self.average(of: controls, in: CGRect(x: 4, y: 4, width: 39, height: 8)) ?? source.windowBackground
        let pressedFace = Self.average(of: controls, in: CGRect(x: 4, y: 19, width: 39, height: 8)) ?? face
        let button = source.buttonText.readable(on: face, ratio: 4.5)
        self.button = button
        self.pressedButton = source.buttonText.readable(on: pressedFace, ratio: 4.5)
        self.disabledButton = button.mixed(with: face, by: Self.disabledFade)

        let bar = Self.average(of: frame, in: CGRect(x: 64, y: 4, width: 1, height: 7)) ?? source.windowBackground
        let inactiveBar = Self.average(of: frame, in: CGRect(x: 64, y: 25, width: 1, height: 7)) ?? bar
        self.title = (titleFont?.color(isActive: true) ?? source.windowText).readable(on: bar, ratio: 4.5)
        self.inactiveTitle = (titleFont?.color(isActive: false) ?? source.windowText).readable(on: inactiveBar, ratio: 4.5)
    }

    func buttonText(isPressed: Bool = false, isEnabled: Bool = true) -> SkinColor {
        guard isEnabled else { return self.disabledButton }
        return isPressed ? self.pressedButton : self.button
    }

    func titleText(isActive: Bool) -> SkinColor {
        isActive ? self.title : self.inactiveTitle
    }

    private static func average(of sheet: CGImage?, in area: CGRect) -> SkinColor? {
        guard let bitmap = sheet?.cropping(to: area).flatMap(SkinBitmap.init) else { return nil }
        return SkinColor(averageOf: bitmap.points.compactMap { bitmap[$0] })
    }
}

private extension WinampWindowColors.List {
    init(_ source: Source, currentText: SkinColor) {
        let tones = SkinTones(isDark: OKLabColor(source.background).luminance < 0.18, surfaceOpacity: 1)
        let base = tones.background(OKLabColor(source.background))
        let text = OKLabColor(source.text)
        let selection = Self.selection(OKLabColor(source.selection), on: base, keeping: text) ?? tones.surface(OKLabColor(source.selection), on: base)
        let hardest = tones.isDark == (selection.luminance > base.luminance) ? selection : base
        self.background = SkinColor(base)
        self.text = SkinColor(text.readable(on: hardest, ratio: 6))
        self.secondaryText = SkinColor(text.mixed(with: base, amount: 0.25).readable(on: hardest, ratio: 4.5))
        self.currentText = SkinColor(OKLabColor(currentText).readable(on: hardest, ratio: 4.5))
        self.selection = SkinColor(selection)
    }

    private static func selection(_ source: OKLabColor, on base: OKLabColor, keeping text: OKLabColor) -> OKLabColor? {
        stride(from: 0, through: 0.5, by: 0.05).lazy.map { source.mixed(with: base, amount: $0) }.first {
            $0.distance(to: base) >= SkinTones.minimumDistance && text.readable(on: $0, ratio: 6) == text && text.readable(on: base, ratio: 6) == text
        }
    }
}

private struct Source {
    private static let grid = SkinColor(0x00C6FF)
    private static let standard: [UInt32] = [
        0x000000, 0x00FF00, 0x24243C, 0x393842, 0xFFFFFF, 0x8494A5, 0x0000C6, 0x484878, 0xFFFFFF, 0x6C6CB4, 0x24243C, 0x12121E,
    ]

    private let colors: [SkinColor]

    init(_ controls: CGImage?) {
        let row = controls?.cropping(to: CGRect(x: 48, y: 0, width: 2 * Self.standard.count, height: 1)).flatMap(SkinBitmap.init)
        self.colors = Self.standard.enumerated().map { index, standard in
            let color = row?[SkinPoint(x: 2 * index, y: 0)]
            return color.flatMap { $0 == Self.grid ? nil : $0 } ?? SkinColor(standard)
        }
    }

    var background: SkinColor {
        self.colors[0]
    }

    var text: SkinColor {
        self.colors[1]
    }

    var windowBackground: SkinColor {
        self.colors[2]
    }

    var buttonText: SkinColor {
        self.colors[3]
    }

    var windowText: SkinColor {
        self.colors[4]
    }

    var divider: SkinColor {
        self.colors[5]
    }

    var selection: SkinColor {
        self.colors[6]
    }

    var headerBackground: SkinColor {
        self.colors[7]
    }

    var headerText: SkinColor {
        self.colors[8]
    }

    var headerTop: SkinColor {
        self.colors[9]
    }

    var headerBottom: SkinColor {
        self.colors[11]
    }
}
