import SwiftUI

@MainActor
@Observable
final class PageSummary {
    private var pages: [(id: UUID, text: String)] = []

    var text: String? {
        self.pages.last?.text
    }

    func show(_ text: String, for id: UUID, isRoot: Bool) {
        if let index = self.pages.firstIndex(where: { $0.id == id }) {
            self.pages[index].text = text
        } else {
            self.pages.insert((id, text), at: isRoot ? 0 : self.pages.endIndex)
        }
    }

    func remove(_ id: UUID) {
        self.pages.removeAll { $0.id == id }
    }
}

extension EnvironmentValues {
    @Entry var pageSummary: PageSummary?
    @Entry var isRootPage = true
}

extension View {
    func pageTitle(_ title: String, summary: String? = nil) -> some View {
        self.navigationTitle(title).modifier(PageSummaryModifier(text: summary ?? title))
    }
}

private struct PageSummaryModifier: ViewModifier {
    let text: String
    @Environment(\.pageSummary) private var summary
    @Environment(\.isRootPage) private var isRoot
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { self.summary?.show(self.text, for: self.id, isRoot: self.isRoot) }
            .onChange(of: self.text) { self.summary?.show($1, for: self.id, isRoot: self.isRoot) }
            .onDisappear { self.summary?.remove(self.id) }
    }
}
