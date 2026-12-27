import SwiftUI

struct WinampWindow: View {
    let skin: WinampSkin
    let layout: WinampLayout
    @State private var winamp: WinampPlayer

    init(skin: WinampSkin, layout: WinampLayout, player: PlayerService, actions: WinampPlayer.Actions, themes: ThemeStore) {
        self.skin = skin
        self.layout = layout
        self._winamp = State(initialValue: WinampPlayer(player: player, actions: actions, themes: themes))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WinampPlayerView(winamp: self.winamp, skin: self.skin, layout: self.layout)
            if self.layout.isPlaylistOpen {
                WinampPlaylistView(winamp: self.winamp, skin: self.skin, layout: self.layout)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .task { await self.winamp.themes.loadPreviews() }
    }
}
