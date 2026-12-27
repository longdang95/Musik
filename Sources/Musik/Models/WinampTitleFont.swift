import CoreGraphics

struct WinampTitleFont {
    private static let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
    private static let height = 7
    private static let spaceWidth = 5
    private static let rows = (active: 88, inactive: 96)
    private static let splitRows = [
        (row: 94, copy: 95, columns: 0 ..< 194), (row: 102, copy: 108, columns: 0 ..< 194), (row: 85, copy: 87, columns: 127 ..< 152),
    ]

    private let active: [Character: SkinBitmap]
    private let inactive: [Character: SkinBitmap]

    init?(sheet: CGImage) {
        self.active = Self.glyphs(in: sheet, row: Self.rows.active)
        self.inactive = Self.glyphs(in: sheet, row: Self.rows.inactive)
        guard !self.active.isEmpty, !self.inactive.isEmpty else { return nil }
    }

    func draw(_ text: String, isActive: Bool) -> CGImage? {
        let glyphs = isActive ? self.active : self.inactive
        let letters = text.uppercased().map { $0 == " " ? SkinBitmap(width: Self.spaceWidth, height: Self.height) : glyphs[$0] }
        guard !letters.isEmpty, !letters.contains(nil) else { return nil }
        var title = SkinBitmap(width: letters.compactMap(\.self).reduce(0) { $0 + $1.width }, height: Self.height)
        var x = 0
        for letter in letters.compactMap(\.self) {
            title.draw(letter, at: SkinPoint(x: x, y: 0))
            x += letter.width
        }
        return title.image
    }

    func color(isActive: Bool) -> SkinColor? {
        (isActive ? self.active : self.inactive).values
            .flatMap { glyph in glyph.points.compactMap { glyph[$0] } }
            .max { $0.luminance < $1.luminance }
    }

    private static func glyphs(in sheet: CGImage, row: Int) -> [Character: SkinBitmap] {
        guard let grid = self.gridColor(of: sheet),
              let strip = sheet.cropping(to: CGRect(x: 0, y: row, width: sheet.width, height: self.height)).flatMap(SkinBitmap.init)
        else { return [:] }
        let columns = (0 ..< strip.width).filter { strip[SkinPoint(x: $0, y: 0)] != grid }
        let cells = columns.reduce(into: [ClosedRange<Int>]()) { cells, x in
            if let last = cells.last, last.upperBound == x - 1 {
                cells[cells.count - 1] = last.lowerBound ... x
            } else {
                cells.append(x ... x)
            }
        }
        guard cells.count == self.letters.count, strip.height == self.height else { return [:] }
        let glyphs = cells.map { strip.cropped(columns: $0, rows: 0 ... self.height - 1) }
        return Dictionary(uniqueKeysWithValues: zip(self.letters, glyphs))
    }

    private static func gridColor(of sheet: CGImage) -> SkinColor? {
        sheet.cropping(to: CGRect(x: 0, y: self.rows.active, width: 1, height: 1)).flatMap(SkinBitmap.init)?[SkinPoint(x: 0, y: 0)]
    }
}

extension WinampTitleFont {
    static func joinSplitRows(of sheet: CGImage) -> CGImage? {
        let size = CGSize(width: sheet.width, height: sheet.height)
        guard let grid = self.gridColor(of: sheet), let context = CGContext.skinCanvas(size: size) else { return sheet }
        context.draw(sheet, in: CGRect(origin: .zero, size: size))
        for split in self.splitRows {
            let row = CGRect(x: split.columns.lowerBound, y: split.row, width: split.columns.count, height: 1)
            let copy = sheet.cropping(to: row.offsetBy(dx: 0, dy: CGFloat(split.copy - split.row)))
            guard let copy, let old = sheet.cropping(to: row).flatMap(SkinBitmap.init), old.points.allSatisfy({ old[$0] == grid }) else { continue }
            context.draw(copy, in: CGRect(x: row.minX, y: size.height - row.maxY, width: row.width, height: 1))
        }
        return context.makeImage()
    }
}

extension WinampSkin {
    func title(_ text: String, isActive: Bool) -> CGImage? {
        self.titleFont?.draw(text, isActive: isActive)
    }
}
