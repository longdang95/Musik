import Foundation
import Observation

@MainActor
@Observable
final class WinampPlaylist {
    private struct Hold {
        let id: WinampControl.ID
        let grip: CGFloat?
    }

    static let listFrame = CGRect(x: 12, y: 23, width: 243, height: WinampLayout.playlistHeight - 64)

    @ObservationIgnored let player: PlayerService
    @ObservationIgnored private let themes: ThemeStore
    @ObservationIgnored private var hold: Hold?
    private var pressedControl: WinampControl.ID?
    private var selection: QueueEntry.ID?
    private var position: CGFloat = 0

    init(player: PlayerService, themes: ThemeStore) {
        self.player = player
        self.themes = themes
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
        [self.scrollControl, self.closeControl]
    }

    var sprites: [WinampSprite] {
        WinampSprite.playlistFrame + self.controls.flatMap { $0.sprites(isPressed: $0.id == self.pressedControl) }
    }

    func scroll(by distance: CGFloat) {
        self.scroll(to: self.offset + distance)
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
    func press(at point: CGPoint, clickCount: Int = 1) -> WinampPlayer.Press {
        if let control = self.controls.last(where: { $0.frame.contains(point) }) {
            guard control.control.isEnabled else { return .nothing }
            let grip = control.slider?.grip(at: point.y)
            self.hold = Hold(id: control.id, grip: grip)
            self.pressedControl = control.id
            if grip == nil {
                control.slider?.move(to: point.y, grip: nil)
            }
            return .control
        }
        if Self.listFrame.contains(point) {
            self.clickRow(at: point.y, clickCount: clickCount)
            return .control
        }
        return point.y < WinampSprite.playlistTitle.frame.maxY ? .windowDrag : .nothing
    }

    func drag(to point: CGPoint) {
        guard let hold, let held = self.controls.first(where: { $0.id == hold.id }) else { return }
        guard let slider = held.slider else {
            self.pressedControl = held.frame.contains(point) ? hold.id : nil
            return
        }
        if held.control.isEnabled {
            slider.move(to: point.y, grip: hold.grip)
        }
    }

    func release(at point: CGPoint) {
        self.drag(to: point)
        let released = self.pressedControl
        self.hold = nil
        self.pressedControl = nil
        self.controls.first { $0.id == released }?.control.action()
    }

    private var maximumOffset: CGFloat {
        max(0, CGFloat(self.player.queueEntries.count) * WinampPlaylistRow.height - Self.listFrame.height)
    }

    private var scrollControl: WinampControl {
        let maximum = self.maximumOffset
        let offset = self.offset
        let page = Self.listFrame.height - WinampPlaylistRow.height
        let slider = WinampSlider(
            track: .playlistRightEdge, thumb: .playlistHandle, travel: WinampLayout.playlistHeight - 76, isVertical: true,
            step: maximum > 0 ? page / maximum : 0, value: maximum > 0 ? offset / maximum : 0
        ) { self.scroll(to: $0 * maximum) }
        let first = Int((offset / WinampPlaylistRow.height).rounded(.up)) + 1
        let control = PlayerControl(
            symbol: "arrow.up.arrow.down", label: String(localized: "Scroll Queue"),
            value: self.isEmpty ? nil : "\(first) / \(self.player.queueEntries.count)", isEnabled: maximum > 0
        ) {
            if [0, maximum].contains(self.offset) {
                HapticService.sliderBoundary()
            }
        }
        var item = WinampControl(id: AccessibilityID.MiniPlayer.queueScroller, slider: slider, pressedOffset: 9, control: control)
        item.frame = CGRect(x: 260, y: 20, width: 8, height: WinampLayout.playlistHeight - 58)
        return item
    }

    private var closeControl: WinampControl {
        let pressed = WinampSprite.playlistClosePressed
        let control = PlayerControl(symbol: "xmark", label: String(localized: "Hide Queue")) { [themes] in
            themes.winampLayout.isPlaylistOpen = false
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
