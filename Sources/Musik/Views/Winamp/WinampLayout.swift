import CoreGraphics

struct WinampLayout: Equatable {
    static let playlistHeight: CGFloat = 203

    var isDoubleSize = true
    var isPlaylistOpen = false

    var scale: CGFloat {
        self.isDoubleSize ? 2 : 1
    }

    var playerSize: CGSize {
        CGSize(width: WinampSkin.playerSize.width * self.scale, height: WinampSkin.playerSize.height * self.scale)
    }

    var playlistSize: CGSize {
        CGSize(width: self.playerSize.width, height: Self.playlistHeight * self.scale)
    }

    var size: CGSize {
        CGSize(width: self.playerSize.width, height: self.playerSize.height + (self.isPlaylistOpen ? self.playlistSize.height : 0))
    }
}
