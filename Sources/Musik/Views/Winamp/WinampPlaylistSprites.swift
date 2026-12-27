import CoreGraphics

extension WinampSprite {
    static let playlistBottom = Int(WinampLayout.playlistHeight) - 38

    static let playlistTitle = WinampSprite(.playlist, (26, 0), (100, 20), at: (87, 0))
    static let playlistRightEdge = WinampSprite(.playlist, (31, 42), (20, 29), at: (255, 20))
    static let playlistHandle = WinampSprite(.playlist, (52, 53), (8, 18), at: (260, 20))
    static let playlistClosePressed = WinampSprite(.playlist, (52, 42), (9, 9), at: (264, 3))

    static let playlistCorner = WinampSprite(.playlist, (126, 72), (150, 38), at: (125, playlistBottom))

    static func playlistFrame(height: CGFloat) -> [WinampSprite] {
        let bottom = Int(height) - 38
        let top = stride(from: 25, to: 250, by: 25).map { WinampSprite(.playlist, (127, 0), (25, 20), at: ($0, 0)) }
        let sides = stride(from: 20, to: bottom, by: 29).flatMap { y in
            [WinampSprite(.playlist, (0, 42), (12, 29), at: (0, y)), WinampSprite(.playlist, (31, 42), (20, 29), at: (255, y))]
        }
        return top + sides + [
            .playlistTitle,
            WinampSprite(.playlist, (0, 0), (25, 20), at: (0, 0)),
            WinampSprite(.playlist, (153, 0), (25, 20), at: (250, 0)),
            WinampSprite(.playlist, (0, 72), (125, 38), at: (0, bottom)),
            .playlistCorner.moved(y: CGFloat(bottom - self.playlistBottom)),
        ]
    }
}
