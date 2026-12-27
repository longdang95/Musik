import CoreGraphics

struct WinampLayout: Equatable {
    static let playlistHeight: CGFloat = 203

    var isDoubleSize = true
    var isPlaylistOpen = false
    var isLyricsOpen = false

    var isLowerWindowOpen: Bool {
        self.isPlaylistOpen || self.isLyricsOpen
    }

    var isShowingList: Bool {
        self.isPlaylistOpen && !self.isLyricsOpen
    }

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
        CGSize(width: self.playerSize.width, height: self.playerSize.height + (self.isLowerWindowOpen ? self.playlistSize.height : 0))
    }

    mutating func showList() {
        self.isPlaylistOpen = true
        self.isLyricsOpen = false
    }

    mutating func closeLowerWindow() {
        self.isPlaylistOpen = false
        self.isLyricsOpen = false
    }
}
