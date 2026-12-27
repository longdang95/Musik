import CoreGraphics

enum WinampPressedCorner {
    private static let light = 0x60
    private static let shade = 0.4
    private static let listLabel = (columns: 4 ... 17, rows: 5 ... 12)

    static func sheet(for skin: WinampSkin) -> CGImage? {
        guard var corner = skin.image(.playlistCorner).flatMap(SkinBitmap.init) else { return nil }
        for button in WinampSprite.smallTransport {
            self.press(button, in: &corner) { $0.points }
        }
        self.press(.pressedList, in: &corner) { _ in
            self.listLabel.rows.flatMap { y in self.listLabel.columns.map { SkinPoint(x: $0, y: y) } }
        }
        return corner.image
    }

    private static func press(_ button: WinampSprite, in corner: inout SkinBitmap, from seeds: (SkinBitmap) -> [SkinPoint]) {
        let origin = SkinPoint(x: Int(button.source.minX), y: Int(button.source.minY))
        let size = (width: Int(button.source.width), height: Int(button.source.height))
        var face = corner.cropped(columns: origin.x ... origin.x + size.width - 1, rows: origin.y ... origin.y + size.height - 1)
        guard let dark = face.darkest(columns: 0 ... size.width - 1, rows: 0 ... size.height - 1) else { return }
        for point in face.region(from: seeds(face), where: { $0.luminance >= self.light }) {
            face[point] = face[point]?.mixed(with: dark, by: self.shade)
        }
        corner.draw(face, at: origin)
    }
}

extension WinampSprite {
    static let pressedList = Self.pressedCorner(x: 231, y: 173, width: 22, height: 18)
    static let smallTransport = [(129, 9), (138, 9), (147, 10), (157, 10), (167, 9), (176, 10)].map {
        Self.pressedCorner(x: $0, y: 186, width: $1, height: 9)
    }

    private static func pressedCorner(x: Int, y: Int, width: Int, height: Int) -> WinampSprite {
        let corner = WinampSprite.playlistCorner.position
        return WinampSprite(.pressedCorner, (x - Int(corner.x), y - Int(corner.y)), (width, height), at: (x, y))
    }
}
