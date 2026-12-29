import SwiftUI

extension View {
    func keepsRowsInView<Row: Hashable>(_ rows: @escaping () -> [Row], playing: @escaping () -> Row?) -> some View {
        self.modifier(KeepsRowsInView(rows: rows, playing: playing))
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
    let rows: () -> [Row]
    let playing: () -> Row?
    @State private var visible = VisibleRows<Row>()
    @Environment(\.textMetrics) private var metrics

    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content
                .onScrollTargetVisibilityChange(idType: Row.self, threshold: 0.1) { [visible = self.visible, metrics = self.metrics] in visible.ids[metrics] = $0 }
                .onChange(of: self.metrics) { old, new in
                    let shown = self.visible.ids[old] ?? []
                    self.visible.ids = [new: self.visible.ids[new] ?? shown]
                    self.keepPlace(of: Set(shown), proxy)
                }
        }
    }

    private func keepPlace(of shown: Set<Row>, _ proxy: ScrollViewProxy) {
        let rows = self.rows()
        let visible = rows.filter(shown.contains)
        let isAtTop = visible.isEmpty || visible.first == rows.first
        if let playing = self.playing(), shown.contains(playing) {
            proxy.scrollTo(playing, anchor: isAtTop ? nil : .center)
        } else if !isAtTop {
            proxy.scrollTo(visible[visible.count / 2], anchor: .center)
        }
    }
}
