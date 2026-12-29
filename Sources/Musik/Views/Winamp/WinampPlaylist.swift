import Foundation
import Observation

@MainActor
@Observable
final class WinampPlaylist: WinampPointerModel {
    private struct Position: Equatable {
        var offset: CGFloat = 0
        var rowHeight: CGFloat

        func frame(of row: Int) -> ClosedRange<CGFloat> {
            let top = CGFloat(row) * self.rowHeight - self.offset
            return top ... top + self.rowHeight
        }
    }

    let hold = WinampHold()
    @ObservationIgnored let lyrics: WinampLyrics
    @ObservationIgnored let winamp: WinampPlayer
    @ObservationIgnored let airPlayAnchor = AirPlayPickerAnchor()
    @ObservationIgnored let saver = QueuePlaylistSaver()
    @ObservationIgnored var openSongMenu: (() -> Void)?
    @ObservationIgnored var openQueueMenu: (() -> Void)?
    private var selection: QueueEntry.ID?
    private var position: Position

    init(_ winamp: WinampPlayer) {
        self.winamp = winamp
        self.lyrics = WinampLyrics(winamp)
        self.position = Position(rowHeight: winamp.textMetrics.rowHeight)
    }

    var player: PlayerService {
        self.winamp.player
    }

    var menu: [WinampMenuItem] {
        self.winamp.menu
    }

    var actions: QueueActions {
        QueueActions(player: self.player)
    }

    var isShowingLyrics: Bool {
        self.layout.isLyricsOpen
    }

    var layout: WinampLayout {
        self.winamp.layout
    }

    var metrics: WinampTextMetrics {
        self.winamp.textMetrics
    }

    var clock: WinampClock? {
        self.winamp.clock
    }

    var isEmpty: Bool {
        self.player.queueEntries.isEmpty
    }

    var offset: CGFloat {
        let height = self.metrics.rowHeight
        guard self.position.rowHeight != height else { return min(self.position.offset, self.maximumOffset) }
        return self.resizedOffset(from: self.position, to: height)
    }

    var rows: [WinampPlaylistRow] {
        let entries = self.player.queueEntries
        let current = self.player.queueEntryIDOwningCurrentPlayback
        let (offset, height) = (self.offset, self.metrics.rowHeight)
        let first = Int(offset / height)
        let end = Int(((offset + self.listFrame.height) / height).rounded(.up))
        return entries.indices.clamped(to: first ..< end).map { index in
            let entry = entries[index]
            return WinampPlaylistRow(
                entry, index: index, isTitleFirst: !self.metrics.usesSkinFont, isCurrent: entry.id == current, isSelected: entry.id == self.selection
            )
        }
    }

    var controls: [WinampControl] {
        (self.isShowingLyrics ? self.lyrics.lineControls + [self.lyrics.scrollControl] : [self.scrollControl])
            + self.closeControls + self.bottomControls
    }

    var sprites: [WinampSprite] {
        WinampSprite.playlistFrame(height: self.layout.lowerHeight) + self.hold.sprites(of: self.controls)
    }

    func scroll(by distance: CGFloat) {
        if self.isShowingLyrics {
            self.lyrics.scroll(by: distance)
        } else {
            self.scroll(to: self.offset + distance)
        }
    }

    func keepPlace() {
        self.position = Position(offset: self.offset, rowHeight: self.metrics.rowHeight)
    }

    func showCurrentSong() {
        guard let index = self.player.activePlaybackQueueIndex else { return }
        let height = self.metrics.rowHeight
        let top = CGFloat(index) * height
        let bottom = top + height
        guard bottom <= self.offset || top >= self.offset + self.listFrame.height else { return }
        self.scroll(to: (top + bottom - self.listFrame.height) / 2)
    }

    private func resizedOffset(from old: Position, to height: CGFloat) -> CGFloat {
        let list = self.listFrame.height
        var resized = Position(offset: min((old.offset / old.rowHeight * height).rounded(), self.maximumOffset), rowHeight: height)
        if let index = self.player.activePlaybackQueueIndex {
            let (before, after) = (old.frame(of: index), resized.frame(of: index))
            if before.upperBound > 0, before.lowerBound < list, after.lowerBound < 0 || after.upperBound > list {
                resized.offset = min(max(((CGFloat(index) + 0.5) * height - list / 2).rounded(), 0), self.maximumOffset)
            }
        }
        return resized.offset
    }

    func play(_ id: QueueEntry.ID) {
        self.actions.play(id)
    }

    @discardableResult
    func press(at point: CGPoint, clickCount: Int = 1) -> WinampPress {
        if let press = self.pressControl(at: point) {
            return press
        }
        if self.listFrame.contains(point) {
            if !self.isShowingLyrics {
                self.clickRow(at: point.y, clickCount: clickCount)
            }
            return .control
        }
        return point.y < WinampSprite.playlistTitle.frame.maxY ? .titleBar(clickCount: clickCount, in: self.winamp.place) : .nothing
    }

    func menu(at point: CGPoint) -> [WinampMenuItem] {
        guard self.winamp.place == .mainWindow, !self.isShowingLyrics, self.listFrame.contains(point),
              let entry = self.player.queueEntries[safe: self.index(at: point.y)]
        else { return self.menu }
        self.selection = entry.id
        return self.rowMenu(at: self.index(at: point.y))
    }

    private var listFrame: CGRect {
        self.layout.listFrame
    }

    private var maximumOffset: CGFloat {
        max(0, CGFloat(self.player.queueEntries.count) * self.metrics.rowHeight - self.listFrame.height)
    }

    private var scrollControl: WinampControl {
        let maximum = self.maximumOffset
        let offset = self.offset
        let page = self.listFrame.height - self.metrics.rowHeight
        let first = Int((offset / self.metrics.rowHeight).rounded(.up)) + 1
        return self.layout.scroller(
            label: String(localized: "Scroll Queue"), text: self.isEmpty ? nil : "\(first) / \(self.player.queueEntries.count)",
            value: maximum > 0 ? offset / maximum : 0, step: maximum > 0 ? page / maximum : 0
        ) { self.scroll(to: $0 * maximum) }
    }

    private var closeControls: [WinampControl] {
        guard self.isShowingLyrics || self.winamp.place == .miniPlayer else { return [] }
        let pressed = WinampSprite.playlistClosePressed
        let control = PlayerControl(symbol: "xmark", label: self.isShowingLyrics ? String(localized: "Hide Lyrics") : String(localized: "Hide Queue")) { [winamp = self.winamp] in
            winamp.closeLowerWindow()
        }
        return [WinampControl(id: AccessibilityID.MiniPlayer.queueCloseButton, frame: pressed.frame, pressedSprite: pressed, control: control)]
    }

    private func scroll(to position: CGFloat) {
        let position = Position(offset: min(max(position, 0), self.maximumOffset), rowHeight: self.metrics.rowHeight)
        guard position != self.position else { return }
        self.position = position
    }

    private func index(at y: CGFloat) -> Int {
        Int((y - self.listFrame.minY + self.offset) / self.metrics.rowHeight)
    }

    private func clickRow(at y: CGFloat, clickCount: Int) {
        let id = self.player.queueEntries[safe: self.index(at: y)]?.id
        if clickCount == 2, let id, id == self.selection {
            self.play(id)
        }
        self.selection = id
    }
}

@MainActor
extension WinampLayout {
    func scroller(
        label: String, text: String?, value: Double, step: Double, change: @escaping @MainActor (Double) -> Void
    ) -> WinampControl {
        let slider = WinampSlider(
            track: .playlistRightEdge, thumb: .playlistHandle, travel: self.lowerHeight - 76, isVertical: true,
            step: step, value: value, change: change
        )
        let control = PlayerControl(symbol: "arrow.up.arrow.down", label: label, value: text, isEnabled: step > 0) {
            if [0, 1].contains(value) {
                HapticService.sliderBoundary()
            }
        }
        var item = WinampControl(id: AccessibilityID.MiniPlayer.queueScroller, slider: slider, pressedOffset: 9, control: control)
        item.frame = CGRect(x: 260, y: 20, width: 8, height: self.lowerHeight - 58)
        return item
    }
}
