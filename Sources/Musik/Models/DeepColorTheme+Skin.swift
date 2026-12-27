import SwiftUI

extension DeepColorTheme {
    init(skin: WinampSkin, colorScheme: ColorScheme) {
        let colors = skin.playlistColors
        let tones = SkinTones(isDark: colorScheme == .dark)
        let text = OKLabColor(colors.text)
        let base = tones.background(OKLabColor(colors.background))
        let surface = tones.surface(OKLabColor(colors.selectedBackground), on: base)
        let highlight = surface.composited(over: base, opacity: Self.surfaceOpacity)
        let hardest = tones.isDark == (highlight.luminance > base.luminance) ? highlight : base
        let highlights = skin.visualizerColors.dropFirst(2).map(OKLabColor.init)
        let accent = Self.accent(OKLabColor(colors.currentText), else: highlights, text: text, on: hardest)

        self.source = .skin
        self.depth = .ambient
        self.motion = .calm
        self.mesh = Array(repeating: base, count: 6)
        self.base = base
        self.surface = surface
        self.textBackgrounds = [base, highlight]
        self.contrastLimit = hardest.luminance
        self.primary = text.readable(on: hardest, ratio: 6)
        self.secondary = text.mixed(with: base, amount: 0.25).readable(on: hardest, ratio: 4.5)
        self.tertiary = text.mixed(with: base, amount: 0.4).readable(on: hardest, ratio: 4.5)
        self.accent = accent
        self.onAccent = base.readable(on: accent, ratio: 4.5)
    }

    private static func accent(_ current: OKLabColor, else others: [OKLabColor], text: OKLabColor, on background: OKLabColor) -> OKLabColor {
        let isNeutral = { (color: OKLabColor) in color.chroma < 0.04 }
        let colorful = isNeutral(current) ? others.filter { !isNeutral($0) } : []
        let readable = colorful.filter { $0.readable(on: background, ratio: 4.5) == $0 }
        let choice = (readable.isEmpty ? colorful : readable).max { $0.tintDistance(to: text) < $1.tintDistance(to: text) }
        return (choice ?? current).readable(on: background, ratio: 4.5)
    }
}

extension WinampSkin {
    var colorScheme: ColorScheme {
        OKLabColor(self.playlistColors.background).luminance < 0.18 ? .dark : .light
    }
}

struct SkinTones {
    static let minimumDistance = 0.08

    let isDark: Bool
    var surfaceOpacity = DeepColorTheme.surfaceOpacity

    private func allowsText(_ color: OKLabColor) -> Bool {
        color.contrast(with: OKLabColor(lightness: self.isDark ? 1 : 0, greenRed: 0, blueYellow: 0)) >= 6.24
    }

    func background(_ source: OKLabColor) -> OKLabColor {
        var color = source
        while !self.allowsText(color) {
            color = source.toned(lightness: color.lightness + (self.isDark ? -0.01 : 0.01), chroma: source.chroma)
        }
        return color
    }

    func surface(_ source: OKLabColor, on base: OKLabColor) -> OKLabColor {
        let step = self.isDark ? 0.14 : -0.14
        let shifted = [step, -step].map { base.toned(lightness: base.lightness + $0, chroma: base.chroma) }
        let blends = stride(from: 0, through: 0.9, by: 0.05).map { source.mixed(with: base, amount: $0) }
        return (blends + shifted).first { color in
            color.distance(to: base) >= Self.minimumDistance && self.allowsText(color.composited(over: base, opacity: self.surfaceOpacity))
        } ?? base
    }
}

extension SkinColor {
    init(_ color: OKLabColor) {
        let rgb = (color.displayRGB * 255).rounded(.toNearestOrEven)
        self.init(red: UInt8(rgb.x), green: UInt8(rgb.y), blue: UInt8(rgb.z))
    }

    func readable(on background: SkinColor, ratio: Double) -> SkinColor {
        SkinColor(OKLabColor(self).readable(on: OKLabColor(background), ratio: ratio))
    }
}

extension OKLabColor {
    init(_ color: SkinColor) {
        self.init(red: Double(color.red) / 255, green: Double(color.green) / 255, blue: Double(color.blue) / 255)
    }

    func distance(to other: OKLabColor) -> Double {
        let difference = self.vector - other.vector
        return (difference * difference).sum().squareRoot()
    }
}

private extension OKLabColor {
    func tintDistance(to other: OKLabColor) -> Double {
        hypot(self.greenRed - other.greenRed, self.blueYellow - other.blueYellow)
    }

    func composited(over background: OKLabColor, opacity: Double) -> OKLabColor {
        let rgb = self.displayRGB * opacity + background.displayRGB * (1 - opacity)
        return OKLabColor(red: rgb.x, green: rgb.y, blue: rgb.z)
    }
}
