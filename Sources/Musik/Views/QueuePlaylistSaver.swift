import AppKit

@MainActor
@Observable
final class QueuePlaylistSaver {
    private(set) var isSaving = false

    func canSave(_ player: PlayerService) -> Bool {
        player.library.canPerformAccountMutation && !player.queue.isEmpty && !self.isSaving && player.ytMusicClient != nil
    }

    func promptForTitle(_ player: PlayerService) {
        let songs = player.queue
        let owner = player.library.accountMutationOwner
        let alert = Self.alert("Save Queue to Playlist", "Create a private playlist with all \(songs.count) songs from your queue.", buttons: ["Save", "Cancel"])
        let titleField = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        titleField.placeholderString = "Playlist name"
        alert.accessoryView = titleField
        let handleResponse: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .alertFirstButtonReturn else { return }
            let title = titleField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else {
                Self.alert("Save Failed", "Playlist name is required.", style: .warning).runModal()
                return
            }
            Task { await self.save(title: title, songs: songs, owner: owner, player: player) }
        }
        if let window = NSApp.keyWindow ?? NSApp.mainWindow {
            alert.beginSheetModal(for: window, completionHandler: handleResponse)
        } else {
            handleResponse(alert.runModal())
        }
    }

    private func save(title: String, songs: [Song], owner: MusicAccountMutationOwner, player: PlayerService) async {
        guard player.library.canPerformAccountMutation, player.acceptsAccountMutationOwner(owner), !self.isSaving else { return }
        self.isSaving = true
        defer { self.isSaving = false }
        do {
            _ = try await player.library.saveQueueAsPlaylist(title: title, songs: songs, owner: owner)
            Self.alert("Playlist Saved", "\"\(title)\" was created with \(songs.count) songs.").runModal()
        } catch {
            DiagnosticsLogger.ui.error("Failed to save queue as playlist: \(error.localizedDescription)")
            Self.alert("Save Failed", "Unable to save queue as playlist. Please try again.", style: .warning).runModal()
        }
    }

    private static func alert(_ title: String, _ message: String, style: NSAlert.Style = .informational, buttons: [String] = ["OK"]) -> NSAlert {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = style
        buttons.forEach { alert.addButton(withTitle: $0) }
        return alert
    }
}
