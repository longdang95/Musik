import AppKit
import SwiftUI

struct QueueFooterIconButton: View {
    let systemImage: String
    let helpText: String
    let accessibilityLabel: String
    var isEnabled = true
    var tint = AnyShapeStyle(.skin(\.secondary, else: Color.secondary))
    let action: () -> Void
    @Environment(\.textMetrics) private var metrics

    var body: some View {
        let side = self.metrics.scaled(20)
        Button(action: self.action) {
            Image(systemName: self.systemImage)
                .font(self.metrics.font(12, weight: .medium))
                .foregroundStyle(self.tint)
                .frame(width: side, height: side)
        }
        .buttonStyle(.plain)
        .disabled(!self.isEnabled)
        .opacity(self.isEnabled ? 1 : 0.45)
        .help(self.helpText)
        .accessibilityLabel(self.accessibilityLabel)
    }
}

struct QueueFooterActions: View {
    @Environment(PlayerService.self) private var playerService
    @State private var saver = QueuePlaylistSaver()

    private var actions: QueueActions {
        QueueActions(player: self.playerService)
    }

    var body: some View {
        let player = self.playerService
        let hasQueue = !player.queue.isEmpty
        HStack(spacing: 0) {
            self.history
            Spacer(minLength: 16)
            QueueFooterIconButton(
                systemImage: "shuffle",
                helpText: String(localized: "Shuffle the queue, keeping the current song first."),
                accessibilityLabel: String(localized: "Shuffle"),
                isEnabled: hasQueue,
                action: player.shuffleQueue
            )
            Spacer()
            self.saveButton
            Spacer()
            QueueFooterIconButton(
                systemImage: "trash",
                helpText: String(localized: "Clear the entire queue and stop playback."),
                accessibilityLabel: String(localized: "Clear Queue"),
                isEnabled: hasQueue,
                tint: AnyShapeStyle(Color.red),
                action: self.actions.clear
            )
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var saveButton: some View {
        QueueFooterIconButton(
            systemImage: "text.badge.plus",
            helpText: self.saver.isSaving
                ? String(localized: "Saving queue as playlist…")
                : String(localized: "Save the current queue as a new private playlist."),
            accessibilityLabel: String(localized: "Save to Playlist"),
            isEnabled: self.saver.canSave(self.playerService)
        ) { self.saver.promptForTitle(self.playerService) }
            .accessibilityIdentifier(AccessibilityID.Queue.saveToPlaylistButton)
    }

    private var history: some View {
        let player = self.playerService
        return HStack(spacing: 8) {
            QueueFooterIconButton(
                systemImage: "arrow.uturn.backward",
                helpText: String(localized: "Undo the last queue change."),
                accessibilityLabel: String(localized: "Undo"),
                isEnabled: player.queueEditor.canUndo,
                action: self.actions.undo
            )
            QueueFooterIconButton(
                systemImage: "arrow.uturn.forward",
                helpText: String(localized: "Redo the last undone queue change."),
                accessibilityLabel: String(localized: "Redo"),
                isEnabled: player.queueEditor.canRedo,
                action: self.actions.redo
            )
        }
    }
}
