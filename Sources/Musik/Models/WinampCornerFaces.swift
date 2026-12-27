import CoreGraphics

struct WinampCornerFaces {
    private static let listLabel = (columns: 4 ... 17, rows: 5 ... 12)

    let pressed: CGImage?
    let disabled: CGImage?

    init(_ skin: WinampSkin) {
        let corner = skin.image(.playlistCorner).flatMap(SkinBitmap.init)
        self.pressed = corner.map(Self.pressed)?.image
        self.disabled = corner.map { corner in
            WinampSprite.smallTransport.reduce(into: corner) { Self.change($1, in: &$0) { $0.fade(except: $0.darkRegion(from: $0.border)) } }
        }?.image
    }

    private static func pressed(_ corner: SkinBitmap) -> SkinBitmap {
        var corner = corner
        for button in WinampSprite.smallTransport {
            self.change(button, in: &corner) { self.press(&$0, from: $0.points) }
        }
        let label = self.listLabel.rows.flatMap { y in self.listLabel.columns.map { SkinPoint(x: $0, y: y) } }
        self.change(.pressedList, in: &corner) { self.press(&$0, from: label) }
        return corner
    }

    private static func press(_ face: inout SkinBitmap, from seeds: [SkinPoint]) {
        guard let dark = face.darkest(columns: 0 ... face.width - 1, rows: 0 ... face.height - 1) else { return }
        face.press(face.lightRegion(from: seeds), toward: dark)
    }

    private static func change(_ button: WinampSprite, in corner: inout SkinBitmap, by draw: (inout SkinBitmap) -> Void) {
        let origin = SkinPoint(x: Int(button.source.minX), y: Int(button.source.minY))
        let size = (width: Int(button.source.width), height: Int(button.source.height))
        var face = corner.cropped(columns: origin.x ... origin.x + size.width - 1, rows: origin.y ... origin.y + size.height - 1)
        draw(&face)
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
