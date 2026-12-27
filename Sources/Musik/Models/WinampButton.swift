import CoreGraphics

enum WinampButton: Int, CaseIterable {
    case lyrics, mainWindow, like, airPlay, mute, more

    static let lower: [WinampButton] = [.like, .airPlay, .mute, .more]

    var hasLamp: Bool {
        switch self {
        case .like, .airPlay, .mute: true
        case .lyrics, .mainWindow, .more: false
        }
    }

    var frame: CGRect {
        switch self {
        case .lyrics: CGRect(x: 219, y: 43, width: 23, height: 12)
        case .mainWindow: CGRect(x: 242, y: 43, width: 23, height: 12)
        case .like: Self.playlistFrame(0)
        case .airPlay: Self.playlistFrame(1)
        case .mute: Self.playlistFrame(2)
        case .more: Self.playlistFrame(3)
        }
    }

    var icon: [String] {
        switch self {
        case .lyrics:
            [
                "..##.####",
                "..#.#....",
                "..#...###",
                "###......",
                "###.#####",
            ]
        case .mainWindow:
            [
                "#########",
                "#########",
                "#.......#",
                "#.......#",
                "#########",
            ]
        case .like:
            [
                "....#.....",
                "...##.....",
                "...##.....",
                "##.######.",
                "##.#######",
                "##.######.",
                "##.######.",
                "##..####..",
            ]
        case .airPlay:
            [
                "#########",
                "#.......#",
                "#.......#",
                "#...#...#",
                "##.###.##",
                "..#####..",
                ".#######.",
            ]
        case .mute:
            [
                "...#......",
                "..##......",
                "####.#...#",
                "####..#.#.",
                "####...#..",
                "####..#.#.",
                "..##.#...#",
                "...#......",
            ]
        case .more:
            [
                "##..##..##",
                "##..##..##",
            ]
        }
    }

    private static func playlistFrame(_ index: Int) -> CGRect {
        CGRect(x: CGFloat(14 + 29 * index), y: WinampLayout.playlistHeight - 30, width: 22, height: 18)
    }
}

extension WinampSprite {
    static let faceCell = (width: 23, height: 18)

    static func face(_ button: WinampButton, isOn: Bool = false, isPressed: Bool = false) -> WinampSprite {
        let column = (isOn ? 2 : 0) + (isPressed ? 1 : 0)
        let source = (x: column * self.faceCell.width, y: button.rawValue * self.faceCell.height)
        return WinampSprite(.faces, source, self.faceCell, at: (Int(button.frame.minX), Int(button.frame.minY)))
    }
}

extension WinampControl {
    init(id: String, button: WinampButton, control: PlayerControl) {
        self.init(
            id: id, frame: button.frame, sprite: .face(button, isOn: control.isActive),
            pressedSprite: .face(button, isOn: control.isActive, isPressed: true), control: control
        )
    }
}
