import CoreGraphics

struct WinampLayout: Equatable {
    static let playlistHeight: CGFloat = 203
    static let listWidth: CGFloat = 243

    var isDoubleSize = true
    var isPlaylistOpen = false
    var isLyricsOpen = false
    var lowerHeight = Self.playlistHeight

    static func mainWindow(showsLyrics: Bool, lowerHeight: CGFloat) -> WinampLayout {
        WinampLayout(isDoubleSize: false, isPlaylistOpen: true, isLyricsOpen: showsLyrics, lowerHeight: lowerHeight)
    }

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
        CGSize(width: self.playerSize.width, height: self.lowerHeight * self.scale)
    }

    var lowerStretch: CGFloat {
        self.lowerHeight - Self.playlistHeight
    }

    var listFrame: CGRect {
        CGRect(x: 12, y: 23, width: Self.listWidth, height: self.lowerHeight - 64)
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
