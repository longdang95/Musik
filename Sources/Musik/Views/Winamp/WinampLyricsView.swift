import SwiftUI

struct WinampLyricsView: View {
    let lyrics: WinampLyrics
    let skin: WinampSkin
    let scale: CGFloat

    var body: some View {
        WinampLyricsLines(lyrics: self.lyrics, skin: self.skin, scale: self.scale)
            .background {
                if !self.lyrics.player.isMiniPlayerMiniaturized {
                    Color.clear.followsLyrics()
                }
            }
            .task(id: self.lyrics.player.currentTrack?.videoId) { await self.lyrics.load() }
            .onChange(of: self.lyrics.focus, initial: true) { self.lyrics.showCurrentLine() }
    }
}

private struct WinampLyricsLines: View {
    let lyrics: WinampLyrics
    let skin: WinampSkin
    let scale: CGFloat

    var body: some View {
        let current = self.lyrics.currentLine
        let top = (self.lyrics.top * self.scale).rounded()
        ZStack(alignment: .topLeading) {
            Color.clear
            ForEach(self.lyrics.visibleLines) { line in
                WinampLyricsLineView(line: line, isCurrent: line.id == current, skin: self.skin, scale: self.scale)
                    .offset(y: line.top * self.scale + top)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: self.lyrics.content.lines.joined(separator: "\n")))
        .accessibilityAddTraits(.isStaticText)
        .accessibilityHidden(self.isSynced)
    }

    private var isSynced: Bool {
        if case .synced = self.lyrics.content { true } else { false }
    }
}

private struct WinampLyricsLineView: View {
    let line: WinampLyricsLayout.Line
    let isCurrent: Bool
    let skin: WinampSkin
    let scale: CGFloat

    var body: some View {
        let width = WinampPlaylist.listFrame.width
        let colors = self.skin.playlistColors
        ZStack(alignment: .topLeading) {
            self.isCurrent ? Color(cgColor: colors.selectedBackground.cgColor) : .clear
            ForEach(self.line.rows.indices, id: \.self) { index in
                let row = self.line.rows[index]
                WinampText(lettering: row.lettering(color: colors.text), scale: self.scale)
                    .frame(width: row.width * self.scale, height: WinampLyricsLayout.rowHeight * self.scale)
                    .offset(
                        x: ((width - row.width) / 2).rounded() * self.scale,
                        y: (CGFloat(index) * WinampLyricsLayout.rowHeight + WinampLyricsLayout.lineGap / 2) * self.scale
                    )
            }
        }
        .frame(width: width * self.scale, height: self.line.height * self.scale)
    }
}
