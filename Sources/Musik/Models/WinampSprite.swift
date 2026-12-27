import CoreGraphics

struct WinampSprite: Hashable {
    private(set) var sheet: WinampSkin.Sheet
    private(set) var source: CGRect
    private(set) var position: CGPoint
    private(set) var size: CGSize

    init(_ sheet: WinampSkin.Sheet, _ source: (x: Int, y: Int), _ size: (width: Int, height: Int), at position: (x: Int, y: Int)) {
        self.sheet = sheet
        self.source = CGRect(x: source.x, y: source.y, width: size.width, height: size.height)
        self.position = CGPoint(x: position.x, y: position.y)
        self.size = self.source.size
    }

    var frame: CGRect {
        CGRect(origin: self.position, size: self.size)
    }

    func movingSource(x: Int = 0, y: Int = 0) -> WinampSprite {
        var sprite = self
        sprite.source = self.source.offsetBy(dx: CGFloat(x), dy: CGFloat(y))
        return sprite
    }

    func from(_ sheet: WinampSkin.Sheet) -> WinampSprite {
        var sprite = self
        sprite.sheet = sheet
        return sprite
    }

    func moved(x: CGFloat = 0, y: CGFloat = 0) -> WinampSprite {
        var sprite = self
        sprite.position.x += x
        sprite.position.y += y
        return sprite
    }

    func stretched(width: Int? = nil, height: Int? = nil) -> WinampSprite {
        var sprite = self
        sprite.size = CGSize(width: width.map(CGFloat.init) ?? self.size.width, height: height.map(CGFloat.init) ?? self.size.height)
        return sprite
    }

    static func digit(_ value: Int?, x: Int) -> WinampSprite {
        WinampSprite(.digits, ((value ?? 10) * 9, 0), (9, 13), at: (x, 26))
    }
}

extension WinampSprite {
    static let window = WinampSprite(.main, (0, 0), (275, 116), at: (0, 0))
    static let titleBar = WinampSprite(.titleBar, (27, 0), (275, 14), at: (0, 0))
    static let menu = WinampSprite(.titleBar, (0, 0), (9, 9), at: (6, 3))
    static let minimize = WinampSprite(.titleBar, (9, 0), (9, 9), at: (244, 3))
    static let close = WinampSprite(.titleBar, (18, 0), (9, 9), at: (264, 3))
    static let clutterBar = WinampSprite(.titleBar, (304, 0), (8, 43), at: (10, 22))
    static let doubleSize = WinampSprite(.titleBar, (328, 69), (8, 8), at: (10, 47))
    static let playing = WinampSprite(.playState, (0, 0), (9, 9), at: (26, 28))
    static let paused = WinampSprite(.playState, (9, 0), (9, 9), at: (26, 28))
    static let stopped = WinampSprite(.playState, (18, 0), (9, 9), at: (26, 28))
    static let volumeTrack = WinampSprite(.volume, (0, 0), (68, 13), at: (107, 57))
    static let volumeThumb = WinampSprite(.volume, (15, 422), (14, 11), at: (107, 58))
    static let balanceTrack = WinampSprite(.balance, (9, 0), (38, 13), at: (177, 57))
    static let balanceThumb = WinampSprite(.balance, (15, 422), (14, 11), at: (189, 58))
    static let equalizer = WinampSprite(.shuffleRepeat, (0, 61), (23, 12), at: (219, 58))
    static let playlist = WinampSprite(.shuffleRepeat, (23, 61), (23, 12), at: (242, 58))
    static let positionTrack = WinampSprite(.position, (0, 0), (248, 10), at: (16, 72))
    static let positionThumb = WinampSprite(.position, (248, 0), (29, 10), at: (16, 72))
    static let previous = WinampSprite(.transport, (0, 0), (23, 18), at: (16, 88))
    static let play = WinampSprite(.transport, (23, 0), (23, 18), at: (39, 88))
    static let pause = WinampSprite(.transport, (46, 0), (23, 18), at: (62, 88))
    static let stop = WinampSprite(.transport, (69, 0), (23, 18), at: (85, 88))
    static let next = WinampSprite(.transport, (92, 0), (22, 18), at: (108, 88))
    static let eject = WinampSprite(.transport, (114, 0), (22, 16), at: (136, 89))
    static let shuffle = WinampSprite(.shuffleRepeat, (28, 0), (47, 15), at: (164, 89))
    static let `repeat` = WinampSprite(.shuffleRepeat, (0, 0), (28, 15), at: (210, 89))

    static let idlePlayer: [WinampSprite] = [
        .window, .titleBar, .clutterBar, .stopped, .face(.lyrics), .face(.mainWindow),
        .volumeTrack.movingSource(y: 405), .volumeThumb.moved(x: 51), .balanceTrack, .balanceThumb, .equalizer, .playlist,
        .positionTrack, .positionThumb, .previous, .play, .pause, .stop, .next, .eject, .shuffle, .repeat,
    ]
}

extension WinampSkin {
    func draw(_ sprites: [WinampSprite], in frame: CGRect) -> CGImage? {
        let context = CGContext.skinCanvas(size: frame.size)
        context?.interpolationQuality = .none
        for sprite in sprites {
            guard let image = self.image(sprite) else { continue }
            let isStretched = sprite.size != sprite.source.size
            let size = isStretched ? sprite.size : CGSize(width: image.width, height: image.height)
            let origin = CGPoint(x: sprite.position.x - frame.minX, y: frame.maxY - sprite.position.y - size.height)
            context?.draw(image, in: CGRect(origin: origin, size: size))
        }
        return context?.makeImage()
    }
}
