import CoreGraphics

enum WinampScrollArrow: CaseIterable {
    case up, down, left, right
}

extension WinampSprite {
    static let buttonHeight = 15
    private static let buttonWidth = 47
    private static let buttonCap = 4
    private static let arrowSize = 14

    static func button(width: Int, isPressed: Bool = false, isEnabled: Bool = true) -> [WinampSprite] {
        let y = isPressed && isEnabled ? self.buttonHeight : 0
        return [
            (0, self.buttonCap, 0, self.buttonCap),
            (self.buttonCap, self.buttonWidth - 2 * self.buttonCap, self.buttonCap, width - 2 * self.buttonCap),
            (self.buttonWidth - self.buttonCap, self.buttonCap, width - self.buttonCap, self.buttonCap),
        ].map { source, sourceWidth, x, width in
            WinampSprite(isEnabled ? .controls : .disabledControls, (source, y), (sourceWidth, self.buttonHeight), at: (x, 0)).stretched(width: width)
        }
    }

    static func scrollArrow(_ arrow: WinampScrollArrow, isPressed: Bool = false, isEnabled: Bool = true) -> WinampSprite {
        let source = switch arrow {
        case .up: (x: 0, y: 31)
        case .down: (x: 14, y: 31)
        case .left: (x: 0, y: 45)
        case .right: (x: 14, y: 45)
        }
        return WinampSprite(isEnabled ? .controls : .disabledControls, source, (self.arrowSize, self.arrowSize), at: (0, 0))
            .movingSource(x: isPressed && isEnabled ? 2 * self.arrowSize : 0)
    }

    static func verticalThumb(isPressed: Bool = false) -> WinampSprite {
        WinampSprite(.controls, (isPressed ? 70 : 56, 31), (14, 28), at: (0, 0))
    }

    static func horizontalThumb(isPressed: Bool = false) -> WinampSprite {
        WinampSprite(.controls, (84, isPressed ? 45 : 31), (28, 14), at: (0, 0))
    }
}

extension WinampSkin {
    var disabledControls: CGImage? {
        guard var sheet = self.sheet(.controls)?.cropping(to: CGRect(x: 0, y: 0, width: 47, height: 59)).flatMap(SkinBitmap.init) else { return nil }
        let button = CGRect(x: 0, y: 0, width: 47, height: WinampSprite.buttonHeight)
        for area in [button] + WinampScrollArrow.allCases.map({ WinampSprite.scrollArrow($0).source }) {
            let columns = Int(area.minX) ... Int(area.maxX) - 1
            var face = sheet.cropped(columns: columns, rows: Int(area.minY) ... Int(area.maxY) - 1)
            face.fade(except: face.darkRegion(from: face.border))
            sheet.draw(face, at: SkinPoint(x: columns.lowerBound, y: Int(area.minY)))
        }
        return sheet.image
    }
}
