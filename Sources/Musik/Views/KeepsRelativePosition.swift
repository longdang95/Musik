import SwiftUI

extension View {
    func keepsRelativePosition() -> some View {
        self.modifier(KeepsRelativePosition())
    }
}

private struct KeepsRelativePosition: ViewModifier {
    private struct Place: Equatable {
        let fraction: CGFloat
        let metrics: TextMetrics
    }

    @State private var scrolled = ValueBeforeResize(ScrollGeometry(contentOffset: .zero, contentSize: .zero, contentInsets: EdgeInsets(), containerSize: .zero))
    @State private var position = ScrollPosition()
    @State private var place: Place?
    @Environment(\.textMetrics) private var metrics

    func body(content: Content) -> some View {
        content
            .scrollPosition(self.$position)
            .onScrollGeometryChange(for: ScrollGeometry.self, of: { $0 }, action: { [scrolled = self.scrolled, metrics = self.metrics] _, geometry in
                scrolled.update(at: metrics) { $0 = geometry }
            })
            .onScrollByHand { self.place = nil }
            .onChange(of: self.metrics) { _, metrics in
                let before = self.scrolled.value(before: metrics)
                let fraction = self.place?.fraction ?? before.contentOffset.y / max(before.contentSize.height, 1)
                self.place = Place(fraction: fraction, metrics: metrics)
            }
            .task(id: self.place) {
                guard let place else { return }
                await ScrollSettling.repeat {
                    self.position.scrollTo(y: place.fraction * self.scrolled.latest.contentSize.height)
                    return true
                }
                guard !Task.isCancelled else { return }
                self.place = nil
            }
    }
}
