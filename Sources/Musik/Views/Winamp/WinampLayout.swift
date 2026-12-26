import CoreGraphics

struct WinampLayout: Equatable {
    var isDoubleSize = true

    var scale: CGFloat {
        self.isDoubleSize ? 2 : 1
    }

    var playerSize: CGSize {
        CGSize(width: WinampSkin.playerSize.width * self.scale, height: WinampSkin.playerSize.height * self.scale)
    }

    var size: CGSize {
        self.playerSize
    }
}
