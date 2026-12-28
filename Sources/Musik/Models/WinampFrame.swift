import CoreGraphics

struct WinampFrame: Hashable {
    struct Piece: Identifiable {
        let id: Int
        let sprite: WinampSprite
    }

    static let minimumSize = CGSize(width: 250, height: 34)
    private static let capWidth = 25
    private static let top = 20
    private static let bottom = 14
    private static let left = 11
    private static let right = 8
    private static let titleMargin = 4

    let size: CGSize
    var titleWidth: CGFloat = 0
    var isActive = true
    var isClosePressed = false

    var titleFrame: CGRect {
        let width = Int(self.titleWidth)
        return CGRect(x: (Int(self.size.width) - width) / 2, y: 4, width: width, height: 7)
    }

    var closeFrame: CGRect {
        CGRect(x: Int(self.size.width) - 11, y: 3, width: 9, height: 9)
    }

    var contentFrame: CGRect {
        CGRect(
            x: Self.left, y: Self.top,
            width: Int(self.size.width) - Self.left - Self.right, height: Int(self.size.height) - Self.top - Self.bottom
        )
    }

    var pieces: [Piece] {
        let close = self.isClosePressed ? [WinampSprite(.frame, (148, 42), (9, 9), at: (Int(self.closeFrame.minX), 3))] : []
        return (self.titleBar + self.sides + close).enumerated().map(Piece.init).filter { !$0.sprite.frame.isEmpty }
    }

    var sprites: [WinampSprite] {
        self.pieces.map(\.sprite)
    }

    private var titleBar: [WinampSprite] {
        let width = Int(self.size.width)
        let title = min(Int(self.titleWidth) + 2 * Self.titleMargin, width - 4 * Self.capWidth)
        let start = (width - title) / 2
        let end = start + title
        let caps = [(0, 0), (26, start - Self.capWidth), (78, end), (130, width - Self.capWidth)].map { source, x in
            WinampSprite(.frame, (source, 0), (Self.capWidth, Self.top), at: (x, 0))
        }
        let fills = [
            (116, Self.capWidth, start - Self.capWidth), (64, start, end), (116, end + Self.capWidth, width - Self.capWidth),
        ].map { source, from, to in
            WinampSprite(.frame, (source, 0), (1, Self.top), at: (from, 0)).stretched(width: to - from)
        }
        return (caps + fills).map { $0.movingSource(y: self.isActive ? 0 : 21) }
    }

    private var sides: [WinampSprite] {
        let corner = 125
        let width = Int(self.size.width)
        let bottom = Int(self.size.height) - Self.bottom
        return [
            WinampSprite(.frame, (127, 56), (Self.left, 1), at: (0, Self.top)).stretched(height: bottom - Self.top),
            WinampSprite(.frame, (139, 56), (Self.right, 1), at: (width - Self.right, Self.top)).stretched(height: bottom - Self.top),
            WinampSprite(.frame, (0, 42), (corner, Self.bottom), at: (0, bottom)),
            WinampSprite(.frame, (139, 72), (1, Self.bottom), at: (corner, bottom)).stretched(width: width - 2 * corner),
            WinampSprite(.frame, (0, 57), (corner, Self.bottom), at: (width - corner, bottom)),
        ]
    }
}
