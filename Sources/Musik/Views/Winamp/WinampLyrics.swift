import Foundation
import Observation

struct WinampLyricsSource {
    let service: SyncedLyricsService
    let client: any YTMusicClientProtocol
}

@MainActor
@Observable
final class WinampLyrics {
    struct Focus: Equatable {
        let line: Int?
        let metrics: WinampTextMetrics
        let scale: CGFloat
        let isRomanized: Bool
    }

    private struct Position {
        let content: WinampLyricsContent
        let metrics: WinampTextMetrics
        let offset: CGFloat
        let line: Int
        let lineFraction: CGFloat
    }

    @ObservationIgnored private let winamp: WinampPlayer
    @ObservationIgnored private var cachedLayout: WinampLyricsLayout?
    private var position: Position?

    init(_ winamp: WinampPlayer) {
        self.winamp = winamp
    }

    var player: PlayerService {
        self.winamp.player
    }

    var holdsPlaybackClock: Bool {
        self.winamp.place == .mainWindow ? self.winamp.actions.isWindowVisible() : !self.player.isMiniPlayerMiniaturized
    }

    var client: any YTMusicClientProtocol {
        self.winamp.lyrics.client
    }

    var content: WinampLyricsContent {
        let service = self.winamp.lyrics.service
        guard let track = self.player.currentTrack else { return .message(String(localized: "No Song Playing")) }
        guard !service.isLoading(for: track) else { return .message(String(localized: "Loading lyrics...")) }
        switch service.currentLyrics {
        case let .synced(lyrics) where !lyrics.isEmpty: return .synced(lyrics)
        case let .plain(lyrics) where lyrics.isAvailable: return .plain(lyrics)
        default: return .message(String(localized: "No Lyrics Available"))
        }
    }

    var layout: WinampLyricsLayout {
        let source = WinampLyricsLayout.Source(
            content: self.content, font: self.winamp.themes.activeSkin?.font, metrics: self.metrics,
            scale: self.winamp.layout.scale, isRomanized: self.isRomanized
        )
        if let cachedLayout, cachedLayout.source == source {
            return cachedLayout
        }
        let layout = WinampLyricsLayout(source)
        self.cachedLayout = layout
        return layout
    }

    var metrics: WinampTextMetrics {
        self.winamp.textMetrics
    }

    var currentLine: Int? {
        let line = self.player.currentLyricsLineIndex
        let timeline = self.player.lyricsTimeline
        guard case let .synced(lyrics) = self.content, timeline.isActive, timeline.lineRanges == lyrics.lineRanges else { return nil }
        return line
    }

    var focus: Focus {
        Focus(line: self.currentLine, metrics: self.metrics, scale: self.winamp.layout.scale, isRomanized: self.isRomanized)
    }

    var visibleLines: [WinampLyricsLayout.Line] {
        let top = self.top
        return self.layout.lines.filter { $0.bottom + top > 0 && $0.top + top < self.frame.height }
    }

    var top: CGFloat {
        max(0, (self.frame.height - self.layout.height) / 2) - self.offset
    }

    var lineControls: [WinampControl] {
        guard case let .synced(lyrics) = self.content else { return [] }
        let player = self.player
        let current = self.currentLine
        let top = self.top
        return self.visibleLines.map { line in
            let control = PlayerControl(symbol: "quote.bubble", label: line.text, isActive: line.id == current, isEnabled: SeekScrub.canSeek(player)) {
                Task { await player.seek(to: Double(lyrics.lines[line.id].timeInMs) / 1000) }
            }
            let frame = CGRect(x: self.frame.minX, y: self.frame.minY + top + line.top, width: self.frame.width, height: line.height)
            var item = WinampControl(id: AccessibilityID.MiniPlayer.lyricsLine(index: line.id), frame: frame.intersection(self.frame), control: control)
            item.isSelected = control.isActive
            return item
        }
    }

    var scrollControl: WinampControl {
        let maximum = self.maximumOffset
        let value = maximum > 0 ? self.offset / maximum : 0
        let page = self.frame.height - self.metrics.lyricsRowHeight
        return self.winamp.layout.scroller(
            label: String(localized: "Scroll Lyrics"), text: maximum > 0 ? "\(Int((value * 100).rounded()))%" : nil,
            value: value, step: maximum > 0 ? page / maximum : 0
        ) { self.scroll(to: $0 * maximum) }
    }

    func scroll(by distance: CGFloat) {
        self.scroll(to: self.offset + distance)
    }

    func showCurrentLine() {
        guard let line = self.currentLine.flatMap({ self.layout.lines[safe: $0] }) else { return }
        self.scroll(to: (line.top + line.bottom - self.frame.height) / 2)
    }

    private var frame: CGRect {
        self.winamp.layout.listFrame
    }

    private var isRomanized: Bool {
        self.winamp.themes.settings.romanizationEnabled
    }

    private var offset: CGFloat {
        guard let position, position.content == self.content else { return 0 }
        guard position.metrics != self.metrics, let line = self.layout.lines[safe: position.line] else {
            return min(position.offset, self.maximumOffset)
        }
        return min((line.top + position.lineFraction * line.height).rounded(), self.maximumOffset)
    }

    private var maximumOffset: CGFloat {
        max(0, self.layout.height - self.frame.height)
    }

    private func scroll(to offset: CGFloat) {
        let offset = min(max(offset, 0), self.maximumOffset)
        guard offset != self.offset else { return }
        let line = self.layout.lines.last { $0.top <= offset }
        self.position = Position(
            content: self.content, metrics: self.metrics, offset: offset, line: line?.id ?? 0,
            lineFraction: line.map { (offset - $0.top) / $0.height } ?? 0
        )
    }
}
