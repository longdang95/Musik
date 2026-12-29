import SwiftUI

extension View {
    func keepsRowsInView<Row: Hashable>(_ rows: @escaping () -> [Row], playing: @escaping () -> Row?) -> some View {
        self.modifier(KeepsRowsInView(rows: rows, playing: playing))
    }
}

@MainActor
extension ScrollViewProxy {
    func settle(on id: some Hashable, anchor: UnitPoint?) async {
        for _ in 0 ..< 5 {
            self.scrollTo(id, anchor: anchor)
            guard await (try? Task.sleep(for: .milliseconds(50))) != nil else { return }
        }
    }
}

@MainActor
extension [Song] {
    func playingIndex(in player: PlayerService) -> Int? {
        self.firstIndex { $0.videoId == player.currentTrack?.videoId }
    }
}

private final class VisibleRows<Row: Hashable> {
    var ids: [TextMetrics: [Row]] = [:]
}

private struct KeepsRowsInView<Row: Hashable>: ViewModifier {
    private struct Place: Equatable {
        let row: Row
        let anchor: UnitPoint?
        let metrics: TextMetrics
    }

    let rows: () -> [Row]
    let playing: () -> Row?
    @State private var visible = VisibleRows<Row>()
    @State private var place: Place?
    @Environment(\.textMetrics) private var metrics

    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content
                .onScrollTargetVisibilityChange(idType: Row.self, threshold: 0.1) { [visible = self.visible, metrics = self.metrics] in
                    visible.ids[metrics] = $0
                }
                .onChange(of: self.metrics) { old, new in
                    let shown = self.visible.ids[old] ?? []
                    self.visible.ids = [new: self.visible.ids[new] ?? shown]
                    self.place = self.place.map { Place(row: $0.row, anchor: $0.anchor, metrics: new) }
                        ?? self.place(of: Set(shown), metrics: new)
                }
                .task(id: self.place) {
                    guard let place else { return }
                    await proxy.settle(on: place.row, anchor: place.anchor)
                    guard !Task.isCancelled else { return }
                    self.place = nil
                }
        }
    }

    private func place(of shown: Set<Row>, metrics: TextMetrics) -> Place? {
        let rows = self.rows()
        let visible = rows.filter(shown.contains)
        let isAtTop = visible.isEmpty || visible.first == rows.first
        if let playing = self.playing(), shown.contains(playing) {
            return Place(row: playing, anchor: isAtTop ? nil : .center, metrics: metrics)
        }
        return isAtTop ? nil : Place(row: visible[visible.count / 2], anchor: .center, metrics: metrics)
    }
}
