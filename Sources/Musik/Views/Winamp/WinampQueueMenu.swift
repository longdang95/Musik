import Foundation

extension WinampPlaylist {
    var queueMenu: [WinampMenuItem] {
        let (player, saver, actions) = (self.player, self.saver, self.actions)
        return [
            WinampMenuItem(title: String(localized: "Undo"), isEnabled: player.queueEditor.canUndo, action: actions.undo),
            WinampMenuItem(title: String(localized: "Redo"), isEnabled: player.queueEditor.canRedo, action: actions.redo),
            WinampMenuItem(
                title: String(localized: "Remove Duplicates"), isEnabled: player.queueHasDuplicateEntries,
                action: player.queueEditor.removeDuplicateQueueEntries
            ),
            WinampMenuItem(title: String(localized: "Save to Playlist"), isEnabled: saver.canSave(player)) { saver.promptForTitle(player) },
            WinampMenuItem(title: String(localized: "Clear Queue"), isEnabled: !player.queue.isEmpty, action: actions.clear),
        ]
    }

    func rowMenu(at index: Int) -> [WinampMenuItem] {
        guard let id = self.player.queueEntries[safe: index]?.id else { return [] }
        let actions = self.actions
        return [
            WinampMenuItem(title: String(localized: "Play")) { actions.play(id) },
            WinampMenuItem(title: String(localized: "Remove from Queue"), isEnabled: actions.canEdit(at: index)) { actions.remove(id) },
            self.moveItem(String(localized: "Move Up"), from: index, to: index - 1),
            self.moveItem(String(localized: "Move Down"), from: index, to: index + 2),
        ]
    }

    private func moveItem(_ title: String, from index: Int, to destination: Int) -> WinampMenuItem {
        let actions = self.actions
        return WinampMenuItem(title: title, isEnabled: actions.canMove(from: index, to: destination)) {
            actions.move(from: index, to: destination)
        }
    }
}
