import CoreGraphics

struct WinampSkinFont: Equatable {
    static let letterWidth = CGFloat(Self.cell.width)
    private static let cell = (width: 5, height: 6)
    private static let blankColumn = 30
    private static let rows = ["ABCDEFGHIJKLMNOPQRSTUVWXYZ\"@", "0123456789….:()-'!_+\\/[]^&%,=$#", "ÅÖÄ?*"]
    private static let equivalents: [Character: Character] = [
        "’": "'", "‘": "'", "“": "\"", "”": "\"", "‐": "-", "‑": "-", "–": "-", "—": "-",
    ]

    let color: SkinColor
    private let glyphs: [Character: [SkinColor?]]

    init?(sheet: CGImage) {
        let background = Set(Self.pixels(of: sheet, row: 0, column: Self.blankColumn))
        guard !background.isEmpty else { return nil }
        var glyphs: [Character: [SkinColor?]] = [:]
        for (row, characters) in Self.rows.enumerated() {
            for (column, character) in characters.enumerated() {
                let glyph = Self.pixels(of: sheet, row: row, column: column).map { background.contains($0) ? nil : $0 }
                guard glyph.contains(nil), glyph.contains(where: { $0 != nil }) else { continue }
                glyphs[character] = glyph
            }
        }
        let ink = Dictionary(grouping: glyphs.values.joined().compactMap(\.self), by: \.self)
        guard let color = ink.max(by: { $0.value.count < $1.value.count })?.key else { return nil }
        self.color = color
        self.glyphs = glyphs
    }

    func canDraw(_ text: String) -> Bool {
        Self.characters(of: text).allSatisfy { $0 == " " || self.glyphs[$0] != nil }
    }

    func draw(_ text: String, tint: SkinColor? = nil) -> CGImage? {
        let characters = Self.characters(of: text)
        guard self.canDraw(text), !characters.isEmpty, let context = Self.canvas(columns: characters.count) else { return nil }
        for (column, character) in characters.enumerated() {
            for (index, color) in (self.glyphs[character] ?? []).enumerated() {
                guard let color else { continue }
                context.setFillColor((tint ?? color).cgColor)
                let x = column * Self.cell.width + index % Self.cell.width
                context.fill(CGRect(x: x, y: Self.cell.height - 1 - index / Self.cell.width, width: 1, height: 1))
            }
        }
        return context.makeImage()
    }

    private static func characters(of text: String) -> [Character] {
        text.uppercased().map { $0.isWhitespace ? " " : self.equivalents[$0] ?? $0 }
    }

    private static func canvas(columns: Int) -> CGContext? {
        CGColorSpace(name: CGColorSpace.sRGB).flatMap { space in
            CGContext(
                data: nil, width: columns * self.cell.width, height: self.cell.height, bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        }
    }

    private static func pixels(of sheet: CGImage, row: Int, column: Int) -> [SkinColor] {
        let size = CGSize(width: self.cell.width, height: self.cell.height)
        let source = CGRect(origin: CGPoint(x: column * self.cell.width, y: row * self.cell.height), size: size)
        guard CGRect(x: 0, y: 0, width: sheet.width, height: sheet.height).contains(source),
              let image = sheet.cropping(to: source), let context = CGContext.skinCanvas(size: size)
        else { return [] }
        context.draw(image, in: CGRect(origin: .zero, size: size))
        guard let data = context.data else { return [] }
        return (0 ..< self.cell.width * self.cell.height).map { index in
            let offset = index / self.cell.width * context.bytesPerRow + index % self.cell.width * 4
            let bytes = (0 ..< 3).map { data.load(fromByteOffset: offset + $0, as: UInt8.self) }
            return SkinColor(red: bytes[0], green: bytes[1], blue: bytes[2])
        }
    }
}

struct WinampLettering: Equatable {
    enum Font: Equatable {
        case skin(WinampSkinFont, tint: SkinColor?)
        case system(SkinColor)
    }

    let text: String
    let font: Font
    var metrics = WinampTextMetrics.standard
}

extension WinampSkin {
    func lettering(_ text: String, color: SkinColor? = nil, metrics: WinampTextMetrics = .standard) -> WinampLettering {
        guard metrics.usesSkinFont, let font = self.font, font.canDraw(text) else {
            return WinampLettering(text: text, font: .system(color ?? self.font?.color ?? self.playlistColors.text), metrics: metrics)
        }
        return WinampLettering(text: text, font: .skin(font, tint: color))
    }
}

extension SkinColor {
    var cgColor: CGColor {
        CGColor(srgbRed: CGFloat(self.red) / 255, green: CGFloat(self.green) / 255, blue: CGFloat(self.blue) / 255, alpha: 1)
    }
}
