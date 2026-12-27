import Foundation
import Observation

@MainActor
@Observable
final class WinampPlaylist: WinampPointerModel {
    static let listFrame = CGRect(x: 12, y: 23, width: 243, height: WinampLayout.playlistHeight - 64)

    let hold = WinampHold()
    @ObservationIgnored let lyrics: WinampLyrics
    @ObservationIgnored let winamp: WinampPlayer
    @ObservationIgnored let airPlayAnchor = AirPlayPickerAnchor()
    @ObservationIgnored var openSongMenu: (() -> Void)?
    private var selection: QueueEntry.ID?
    private var position: CGFloat = 0

    init(_ winamp: WinampPlayer) {
        self.winamp = winamp
        self.lyrics = WinampLyrics(winamp)
    }

    var player: PlayerService {
        self.winamp.player
    }

    var menu: [WinampMenuItem] {
        self.winamp.menu
    }

    var isShowingLyrics: Bool {
        self.winamp.themes.winampLayout.isLyricsOpen
    }

    var clock: WinampClock? {
        self.winamp.clock
    }

    var isEmpty: Bool {
        self.player.queueEntries.isEmpty
    }

    var offset: CGFloat {
        min(self.position, self.maximumOffset)
    }

    var rows: [WinampPlaylistRow] {
        let entries = self.player.queueEntries
        let current = self.player.queueEntryIDOwningCurrentPlayback
        let first = Int(self.offset / WinampPlaylistRow.height)
        let end = Int(((self.offset + Self.listFrame.height) / WinampPlaylistRow.height).rounded(.up))
        return entries.indices.clamped(to: first ..< end).map { index in
            let entry = entries[index]
            return WinampPlaylistRow(entry, index: index, isCurrent: entry.id == current, isSelected: entry.id == self.selection)
        }
    }

    var controls: [WinampControl] {
        (self.isShowingLyrics ? self.lyrics.lineControls + [self.lyrics.scrollControl] : [self.scrollControl])
            + [self.closeControl] + self.bottomControls
    }

    var sprites: [WinampSprite] {
        WinampSprite.playlistFrame + self.hold.sprites(of: self.controls)
    }

    func scroll(by distance: CGFloat) {
        if self.isShowingLyrics {
            self.lyrics.scroll(by: distance)
        } else {
            self.scroll(to: self.offset + distance)
        }
    }

    func showCurrentSong() {
        guard let index = self.player.activePlaybackQueueIndex else { return }
        let top = CGFloat(index) * WinampPlaylistRow.height
        let bottom = top + WinampPlaylistRow.height
        guard bottom <= self.offset || top >= self.offset + Self.listFrame.height else { return }
        self.scroll(to: (top + bottom - Self.listFrame.height) / 2)
    }

    func play(_ id: QueueEntry.ID) {
        QueueList.play(id, on: self.player)
    }

    @discardableResult
    func press(at point: CGPoint, clickCount: Int = 1) -> WinampPress {
        if let press = self.pressControl(at: point) {
            return press
        }
        if Self.listFrame.contains(point) {
            if !self.isShowingLyrics {
                self.clickRow(at: point.y, clickCount: clickCount)
            }
            return .control
        }
        return point.y < WinampSprite.playlistTitle.frame.maxY ? .windowDrag : .nothing
    }

    private var maximumOffset: CGFloat {
        max(0, CGFloat(self.player.queueEntries.count) * WinampPlaylistRow.height - Self.listFrame.height)
    }

    private var scrollControl: WinampControl {
        let maximum = self.maximumOffset
        let offset = self.offset
        let page = Self.listFrame.height - WinampPlaylistRow.height
        let first = Int((offset / WinampPlaylistRow.height).rounded(.up)) + 1
        return .playlistScroller(
            label: String(localized: "Scroll Queue"), text: self.isEmpty ? nil : "\(first) / \(self.player.queueEntries.count)",
            value: maximum > 0 ? offset / maximum : 0, step: maximum > 0 ? page / maximum : 0
        ) { self.scroll(to: $0 * maximum) }
    }

    private var closeControl: WinampControl {
        let pressed = WinampSprite.playlistClosePressed
        let control = PlayerControl(symbol: "xmark", label: self.isShowingLyrics ? String(localized: "Hide Lyrics") : String(localized: "Hide Queue")) { [themes = self.winamp.themes] in
            themes.winampLayout.closeLowerWindow()
        }
        return WinampControl(id: AccessibilityID.MiniPlayer.queueCloseButton, frame: pressed.frame, pressedSprite: pressed, control: control)
    }

    private func scroll(to position: CGFloat) {
        let position = min(max(position, 0), self.maximumOffset)
        guard position != self.position else { return }
        self.position = position
    }

    private func clickRow(at y: CGFloat, clickCount: Int) {
        let index = Int((y - Self.listFrame.minY + self.offset) / WinampPlaylistRow.height)
        let id = self.player.queueEntries[safe: index]?.id
        if clickCount == 2, let id, id == self.selection {
            self.play(id)
        }
        self.selection = id
    }
}

@MainActor
extension WinampControl {
    static func playlistScroller(label: String, text: String?, value: Double, step: Double, change: @escaping @MainActor (Double) -> Void) -> WinampControl {
        let slider = WinampSlider(
            track: .playlistRightEdge, thumb: .playlistHandle, travel: WinampLayout.playlistHeight - 76, isVertical: true,
            step: step, value: value, change: change
        )
        let control = PlayerControl(symbol: "arrow.up.arrow.down", label: label, value: text, isEnabled: step > 0) {
            if [0, 1].contains(value) {
                HapticService.sliderBoundary()
            }
        }
        var item = WinampControl(id: AccessibilityID.MiniPlayer.queueScroller, slider: slider, pressedOffset: 9, control: control)
        item.frame = CGRect(x: 260, y: 20, width: 8, height: WinampLayout.playlistHeight - 58)
        return item
    }
}
