import SwiftUI

struct WinampLyricsView: View {
    let lyrics: WinampLyrics
    let skin: WinampSkin
    let scale: CGFloat

    var body: some View {
        WinampLyricsLines(lyrics: self.lyrics, skin: self.skin, scale: self.scale)
            .background {
                if self.lyrics.holdsPlaybackClock {
                    Color.clear.followsLyrics()
                }
            }
            .looksUpLyrics(client: self.lyrics.client)
            .onChange(of: self.lyrics.focus, initial: true) { self.lyrics.showCurrentLine() }
    }
}

private struct WinampLyricsLines: View {
    let lyrics: WinampLyrics
    let skin: WinampSkin
    let scale: CGFloat

    var body: some View {
        let current = self.lyrics.currentLine
        let metrics = self.lyrics.metrics
        let top = (self.lyrics.top * self.scale).rounded()
        ZStack(alignment: .topLeading) {
            Color.clear
            ForEach(self.lyrics.visibleLines) { line in
                WinampLyricsLineView(line: line, isCurrent: line.id == current, skin: self.skin, metrics: metrics, scale: self.scale)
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
    let metrics: WinampTextMetrics
    let scale: CGFloat

    var body: some View {
        let width = WinampLayout.listWidth
        let colors = self.skin.playlistColors
        let background = self.isCurrent ? colors.selectedBackground : colors.background
        ZStack(alignment: .topLeading) {
            self.isCurrent ? Color(cgColor: background.cgColor) : .clear
            ForEach(self.line.rows) { row in
                WinampText(lettering: row.lettering(color: colors.text, background: background), scale: self.scale)
                    .frame(width: row.width * self.scale, height: self.metrics.lyricsRowHeight * self.scale)
                    .offset(
                        x: ((width - row.width) / 2).rounded() * self.scale,
                        y: (CGFloat(row.id) * self.metrics.lyricsRowHeight + self.metrics.lineGap / 2) * self.scale
                    )
            }
        }
        .frame(width: width * self.scale, height: self.line.height * self.scale)
    }
}
