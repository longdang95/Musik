import CoreGraphics

struct WinampLayout: Equatable {
    var scale: CGFloat = 2

    var size: CGSize {
        CGSize(width: WinampSkin.playerSize.width * self.scale, height: WinampSkin.playerSize.height * self.scale)
    }
}
