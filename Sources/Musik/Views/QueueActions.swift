import Foundation

@MainActor
struct QueueActions {
    let player: PlayerService

    func play(_ id: QueueEntry.ID) {
        let player = self.player
        let reservation = player.reserveMusicPlaybackIntent()
        Task {
            guard let intent = player.claimMusicPlaybackIntent(reservation, queueEntryID: id) else { return }
            await player.playFromQueue(entryID: id, intent: intent)
        }
    }

    func canEdit(at index: Int) -> Bool {
        self.player.queueEntries.indices.contains(index) && index != self.player.activePlaybackQueueIndex
    }

    func remove(_ id: QueueEntry.ID) {
        self.player.queueEditor.removeFromQueue(entryIDs: [id])
    }

    func canMove(from index: Int, to destination: Int) -> Bool {
        self.canEdit(at: index) && (0 ... self.player.queueEntries.count).contains(destination) && destination != index && destination != index + 1
    }

    func move(from index: Int, to destination: Int) {
        guard self.canMove(from: index, to: destination) else { return }
        let entries = self.player.queueEntries
        self.player.queueEditor.reorderQueue(entryID: entries[index].id, before: entries[safe: destination]?.id)
    }

    func undo() {
        let intent = self.player.beginMusicPlaybackIntent()
        Task { await self.player.queueEditor.undoQueue(intent: intent) }
    }

    func redo() {
        let intent = self.player.beginMusicPlaybackIntent()
        Task { await self.player.queueEditor.redoQueue(intent: intent) }
    }

    func clear() {
        let intent = self.player.beginMusicPlaybackIntent()
        Task { await self.player.stopAndClearQueue(intent: intent) }
    }
}
