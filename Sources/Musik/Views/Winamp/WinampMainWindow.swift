import SwiftUI

struct WinampMainWindow<Library: View>: View {
    let skin: WinampSkin
    let library: Library
    @State private var winamp: WinampPlayer
    @Environment(\.layoutDirection) private var layoutDirection

    init(skin: WinampSkin, winamp: @autoclosure () -> WinampPlayer, @ViewBuilder library: () -> Library) {
        self.skin = skin
        self.library = library()
        self._winamp = State(initialValue: winamp())
    }

    var body: some View {
        GeometryReader { geometry in
            let height = geometry.size.height.rounded(.down)
            let lowerHeight = max(height - WinampSkin.playerSize.height, WinampLayout.playlistHeight)
            let width = (geometry.size.width - WinampSkin.playerSize.width).rounded(.down)
            HStack(alignment: .top, spacing: 0) {
                WinampMainWindowColumn(winamp: self.winamp, skin: self.skin, lowerHeight: lowerHeight)
                WinampLibraryFrame(
                    skin: self.skin, title: String(localized: "Musicc Library"),
                    size: CGSize(width: max(width, WinampFrame.minimumSize.width), height: max(height, WinampFrame.minimumSize.height)),
                    close: self.winamp.actions.close
                ) {
                    self.library.environment(\.layoutDirection, self.layoutDirection)
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .onChange(of: lowerHeight, initial: true) { self.winamp.mainWindowLowerHeight = $1 }
        }
        .background(Color(cgColor: self.skin.windowColors.background.cgColor))
        .task { await self.winamp.themes.loadPreviews() }
    }
}

private struct WinampMainWindowColumn: View {
    let winamp: WinampPlayer
    let skin: WinampSkin
    let lowerHeight: CGFloat

    var body: some View {
        let layout = WinampLayout.mainWindow(showsLyrics: self.winamp.layout.isLyricsOpen, lowerHeight: self.lowerHeight)
        VStack(spacing: 0) {
            WinampPlayerView(winamp: self.winamp, skin: self.skin, layout: layout)
            WinampPlaylistView(winamp: self.winamp, skin: self.skin, layout: layout)
        }
    }
}
