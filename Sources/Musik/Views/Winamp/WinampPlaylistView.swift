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
            self.content.winampList(in: self.layout, background: self.skin.playlistColors.background)
            WinampPlaylistTime(playlist: self.playlist, skin: self.skin, scale: scale)
            WinampPlaylistControls(playlist: self.playlist, scale: scale)
            WinampAirPlayAnchor(anchor: self.playlist.airPlayAnchor, button: WinampButton.airPlay.frame.offsetBy(dx: 0, dy: self.layout.lowerStretch), scale: scale)
            WinampPlaylistPointerArea(playlist: self.playlist, scale: scale)
        }
        .frame(width: size.width, height: size.height)
        .onChange(of: self.playlist.metrics) { self.playlist.keepPlace() }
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
        let size = CGSize(width: WinampSkin.playerSize.width, height: self.playlist.layout.lowerHeight)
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
        let width = WinampLayout.listWidth
        let offset = (self.playlist.offset * self.scale).rounded()
        let metrics = self.playlist.metrics
        let colors = self.skin.playlistColors
        ZStack(alignment: .topLeading) {
            if self.playlist.isEmpty {
                WinampText(lettering: self.skin.lettering(String(localized: "No Queue"), color: colors.text, metrics: metrics), scale: self.scale)
                    .frame(width: (width - 4) * self.scale, height: metrics.rowHeight * self.scale)
                    .offset(x: 2 * self.scale)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(String(localized: "No Queue"))
            }
            ForEach(self.playlist.rows) { row in
                WinampPlaylistRowView(row: row, skin: self.skin, metrics: metrics, scale: self.scale) { self.playlist.play(row.id) }
                    .accessibilityActions {
                        if self.playlist.winamp.place == .mainWindow {
                            ForEach(self.playlist.rowMenu(at: row.index).dropFirst().filter(\.isEnabled), id: \.title) { item in
                                Button(item.title) { item.action?() }
                            }
                        }
                    }
                    .offset(y: CGFloat(row.index) * metrics.rowHeight * self.scale - offset)
            }
        }
    }
}

private extension View {
    func winampList(in layout: WinampLayout, background: SkinColor) -> some View {
        let frame = layout.listFrame
        let scale = layout.scale
        return self
            .frame(width: frame.width * scale, height: frame.height * scale, alignment: .topLeading)
            .clipped()
            .padding(.vertical, 3 * scale)
            .background(Color(cgColor: background.cgColor))
            .offset(x: frame.minX * scale, y: (frame.minY - 3) * scale)
    }
}

private struct WinampPlaylistRowView: View {
    private static let margin: CGFloat = 2

    let row: WinampPlaylistRow
    let skin: WinampSkin
    let metrics: WinampTextMetrics
    let scale: CGFloat
    let play: () -> Void

    var body: some View {
        let width = WinampLayout.listWidth - 2 * Self.margin
        let number = self.metrics.width(of: self.row.number) + WinampSkinFont.letterWidth
        let duration = self.metrics.width(of: self.row.duration)
        let title = width - number - duration - WinampSkinFont.letterWidth
        HStack(spacing: 0) {
            self.text(self.metrics.usesSkinFont ? self.row.number : "\u{200E}\(self.row.number)\u{200E}", width: number)
            self.text(self.metrics.cut(self.row.title, to: title), width: title)
            Spacer(minLength: 0)
            self.text(self.row.duration, width: duration)
        }
        .padding(.horizontal, Self.margin * self.scale)
        .frame(width: WinampLayout.listWidth * self.scale, height: self.metrics.rowHeight * self.scale)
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
        let lettering = self.skin.lettering(text, color: self.row.isCurrent ? colors.currentText : colors.text, metrics: self.metrics)
        return WinampText(lettering: lettering, scale: self.scale)
            .frame(width: width * self.scale, height: self.metrics.rowHeight * self.scale)
    }
}
