import SwiftUI

struct WinampPlaylistView: View {
    let skin: WinampSkin
    let layout: WinampLayout
    @State private var playlist: WinampPlaylist

    init(winamp: WinampPlayer, skin: WinampSkin, layout: WinampLayout) {
        self.skin = skin
        self.layout = layout
        self._playlist = State(initialValue: WinampPlaylist(winamp))
    }

    var body: some View {
        let size = self.layout.playlistSize
        let scale = self.layout.scale
        ZStack(alignment: .topLeading) {
            WinampPlaylistFrame(playlist: self.playlist, skin: self.skin)
            self.content.winampList(background: self.skin.playlistColors.background, scale: scale)
            WinampPlaylistTime(playlist: self.playlist, skin: self.skin, scale: scale)
            WinampPlaylistControls(playlist: self.playlist, scale: scale)
            WinampAirPlayAnchor(anchor: self.playlist.airPlayAnchor, button: WinampButton.airPlay.frame, scale: scale)
            WinampPlaylistPointerArea(playlist: self.playlist, scale: scale)
        }
        .frame(width: size.width, height: size.height)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(self.playlist.isShowingLyrics ? String(localized: "Lyrics") : String(localized: "Queue"))
        .accessibilityIdentifier(self.playlist.isShowingLyrics ? AccessibilityID.MiniPlayer.lyricsView : AccessibilityID.MiniPlayer.queueView)
    }

    @ViewBuilder
    private var content: some View {
        if self.playlist.isShowingLyrics {
            WinampLyricsView(lyrics: self.playlist.lyrics, skin: self.skin, scale: self.layout.scale)
        } else {
            WinampPlaylistRows(playlist: self.playlist, skin: self.skin, scale: self.layout.scale)
                .onChange(of: self.playlist.player.queueEntryIDOwningCurrentPlayback, initial: true) { self.playlist.showCurrentSong() }
        }
    }
}

private struct WinampPlaylistFrame: View {
    let playlist: WinampPlaylist
    let skin: WinampSkin

    var body: some View {
        let size = CGSize(width: WinampSkin.playerSize.width, height: WinampLayout.playlistHeight)
        WinampImage(image: self.skin.draw(self.playlist.sprites, in: CGRect(origin: .zero, size: size)))
    }
}

private struct WinampPlaylistControls: View {
    let playlist: WinampPlaylist
    let scale: CGFloat

    var body: some View {
        ForEach(self.playlist.controls) { WinampControlElement(item: $0, scale: self.scale) }
    }
}

private struct WinampPlaylistRows: View {
    let playlist: WinampPlaylist
    let skin: WinampSkin
    let scale: CGFloat

    var body: some View {
        let frame = WinampPlaylist.listFrame
        let offset = (self.playlist.offset * self.scale).rounded()
        let colors = self.skin.playlistColors
        ZStack(alignment: .topLeading) {
            if self.playlist.isEmpty {
                WinampText(lettering: self.skin.lettering(String(localized: "No Queue"), color: colors.text), scale: self.scale)
                    .frame(width: (frame.width - 4) * self.scale, height: WinampPlaylistRow.height * self.scale)
                    .offset(x: 2 * self.scale)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(String(localized: "No Queue"))
            }
            ForEach(self.playlist.rows) { row in
                WinampPlaylistRowView(row: row, skin: self.skin, scale: self.scale) { self.playlist.play(row.id) }
                    .offset(y: CGFloat(row.index) * WinampPlaylistRow.height * self.scale - offset)
            }
        }
    }
}

private extension View {
    func winampList(background: SkinColor, scale: CGFloat) -> some View {
        let frame = WinampPlaylist.listFrame
        return self
            .frame(width: frame.width * scale, height: frame.height * scale, alignment: .topLeading)
            .clipped()
            .padding(.vertical, 3 * scale)
            .background(Color(cgColor: background.cgColor))
            .offset(x: frame.minX * scale, y: (frame.minY - 3) * scale)
    }
}

private struct WinampPlaylistRowView: View {
    private static let letterWidth: CGFloat = 5
    private static let margin: CGFloat = 2

    let row: WinampPlaylistRow
    let skin: WinampSkin
    let scale: CGFloat
    let play: () -> Void

    var body: some View {
        let width = WinampPlaylist.listFrame.width - 2 * Self.margin
        let number = CGFloat(self.row.number.count + 1) * Self.letterWidth
        let duration = CGFloat(self.row.duration.count) * Self.letterWidth
        HStack(spacing: 0) {
            self.text(self.row.number, width: number)
            self.text(self.row.title, width: width - number - duration - Self.letterWidth)
            Spacer(minLength: 0)
            self.text(self.row.duration, width: duration)
        }
        .padding(.horizontal, Self.margin * self.scale)
        .frame(width: WinampPlaylist.listFrame.width * self.scale, height: WinampPlaylistRow.height * self.scale)
        .background(self.row.isSelected ? Color(cgColor: self.skin.playlistColors.selectedBackground.cgColor) : .clear)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: self.row.title))
        .accessibilityValue(Text(verbatim: self.row.duration))
        .accessibilityAddTraits(self.row.isCurrent ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, self.play)
        .accessibilityIdentifier(AccessibilityID.MiniPlayer.queueRow(index: self.row.index))
    }

    private func text(_ text: String, width: CGFloat) -> some View {
        let colors = self.skin.playlistColors
        return WinampText(lettering: self.skin.lettering(text, color: self.row.isCurrent ? colors.currentText : colors.text), scale: self.scale)
            .frame(width: width * self.scale, height: WinampPlaylistRow.height * self.scale)
    }
}
