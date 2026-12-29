import SwiftUI

typealias VisibleRows<Row: Hashable> = ValueBeforeResize<Set<Row>>

extension View {
    func keepsRowsInView<Row: Hashable>(_ rows: @escaping () -> [Row], playing: @escaping () -> [Row]) -> some View {
        self.modifier(KeepsTargetsInView(rows: rows, playing: playing))
    }

    func keepsRowsInView<Row: Hashable>(
        _ visible: VisibleRows<Row>, _ rows: @escaping () -> [Row], playing: @escaping () -> [Row]
    ) -> some View {
        self.modifier(KeepsRowsInView(visible: visible, rows: rows, playing: playing))
    }

    func reportsVisibility<Row: Hashable>(of row: Row, to visible: VisibleRows<Row>) -> some View {
        self.modifier(ReportsVisibility(row: row, visible: visible))
    }

    func onScrollByHand(_ action: @escaping () -> Void) -> some View {
        self.onScrollPhaseChange { _, phase in
            if [.tracking, .interacting, .decelerating].contains(phase) {
                action()
            }
        }
    }
}

@MainActor
enum ScrollSettling {
    static func `repeat`(_ step: () -> Bool) async {
        for _ in 0 ..< 5 {
            guard step(), await (try? Task.sleep(for: .milliseconds(50))) != nil else { return }
        }
    }
}

@MainActor
extension [Song] {
    func playingIndices(in player: PlayerService) -> [Int] {
        self.indices.filter { self[$0].videoId == player.currentTrack?.videoId }
    }
}

private struct ReportsVisibility<Row: Hashable>: ViewModifier {
    let row: Row
    let visible: VisibleRows<Row>
    @Environment(\.textMetrics) private var metrics

    func body(content: Content) -> some View {
        content.onScrollVisibilityChange(threshold: 0.1) { [row = self.row, visible = self.visible, metrics = self.metrics] isVisible in
            visible.update(at: metrics) {
                if isVisible {
                    $0.insert(row)
                } else {
                    $0.remove(row)
                }
            }
        }
    }
}

private struct KeepsTargetsInView<Row: Hashable>: ViewModifier {
    let rows: () -> [Row]
    let playing: () -> [Row]
    @State private var visible = VisibleRows<Row>([])
    @Environment(\.textMetrics) private var metrics

    func body(content: Content) -> some View {
        content
            .onScrollTargetVisibilityChange(idType: Row.self, threshold: 0.1) { [visible = self.visible, metrics = self.metrics] rows in
                visible.update(at: metrics) { $0 = Set(rows) }
            }
            .keepsRowsInView(self.visible, self.rows, playing: self.playing)
    }
}

private struct KeepsRowsInView<Row: Hashable>: ViewModifier {
    private struct Place: Equatable {
        let row: Row
        let anchor: UnitPoint?
        let metrics: TextMetrics
    }

    let visible: VisibleRows<Row>
    let rows: () -> [Row]
    let playing: () -> [Row]
    @State private var place: Place?
    @Environment(\.textMetrics) private var metrics

    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content
                .onScrollByHand { self.place = nil }
                .onChange(of: self.metrics) { _, metrics in
                    self.place = self.place.map { Place(row: $0.row, anchor: $0.anchor, metrics: metrics) }
                        ?? self.place(of: self.visible.value(before: metrics), metrics: metrics)
                }
                .task(id: self.place) {
                    guard let place else { return }
                    await ScrollSettling.repeat {
                        proxy.scrollTo(place.row, anchor: place.anchor)
                        return true
                    }
                    guard !Task.isCancelled else { return }
                    self.place = nil
                }
        }
    }

    private func place(of shown: Set<Row>, metrics: TextMetrics) -> Place? {
        let rows = self.rows()
        let visible = rows.filter(shown.contains)
        let isAtTop = visible.isEmpty || visible.first == rows.first
        if let playing = self.playing().first(where: shown.contains) {
            return Place(row: playing, anchor: isAtTop ? nil : .center, metrics: metrics)
        }
        return isAtTop ? nil : Place(row: visible[visible.count / 2], anchor: .center, metrics: metrics)
    }
}
