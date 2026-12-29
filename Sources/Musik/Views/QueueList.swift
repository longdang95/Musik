import SwiftUI

struct QueueList: View {
    let isEditable: Bool

    @Environment(PlayerService.self) private var playerService
    @Environment(\.textMetrics) private var metrics

    var body: some View {
        if self.playerService.queue.isEmpty {
            self.emptyState
        } else {
            ScrollViewReader { proxy in
                self.list.onChange(of: self.metrics) {
                    self.playerService.queueEntryIDOwningCurrentPlayback.map { proxy.scrollTo($0, anchor: .center) }
                }
            }
        }
    }

    private var list: some View {
        List {
            ForEach(Array(self.playerService.queueEntries.enumerated()), id: \.element.id) { index, entry in
                self.row(entry, index: index, isCurrent: index == self.playerService.activePlaybackQueueIndex)
            }
            .onMove(perform: self.moveAction)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .accessibilityIdentifier(AccessibilityID.Queue.scrollView)
    }

    private var actions: QueueActions {
        QueueActions(player: self.playerService)
    }

    private func row(_ entry: QueueEntry, index: Int, isCurrent: Bool) -> some View {
        QueueRow(entry: entry, index: index, isCurrent: isCurrent)
            .moveDisabled(!self.isEditable || isCurrent)
            .swipeActions {
                if self.isEditable, !isCurrent {
                    Button(role: .destructive) {
                        self.actions.remove(entry.id)
                    } label: {
                        Label(String(localized: "Remove from Queue"), systemImage: "minus.circle")
                    }
                }
            }
            .accessibilityIdentifier(AccessibilityID.Queue.row(index: index))
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }

    private var moveAction: ((IndexSet, Int) -> Void)? {
        guard self.isEditable else { return nil }
        return { self.move($0, to: $1) }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "list.bullet")
                .font(.system(size: 40))
                .foregroundStyle(.artworkTertiary)
            Text(String(localized: "No Queue"))
                .font(self.metrics.font(.headline))
                .foregroundStyle(.artworkSecondary)
            Text(String(localized: "Play songs from a playlist or album to build your queue."))
                .font(self.metrics.font(.subheadline))
                .foregroundStyle(.artworkTertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier(AccessibilityID.Queue.emptyState)
    }

    private func move(_ source: IndexSet, to destination: Int) {
        guard source.count == 1, let index = source.first else { return }
        self.actions.move(from: index, to: destination)
    }
}
