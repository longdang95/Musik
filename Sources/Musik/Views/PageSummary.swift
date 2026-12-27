import SwiftUI

@MainActor
@Observable
final class PageSummary {
    private var pages: [(id: UUID, text: String)] = []

    var text: String? {
        self.pages.last?.text
    }

    func show(_ text: String, for id: UUID) {
        if let index = self.pages.firstIndex(where: { $0.id == id }) {
            self.pages[index].text = text
        } else {
            self.pages.append((id, text))
        }
    }

    func remove(_ id: UUID) {
        self.pages.removeAll { $0.id == id }
    }
}

extension EnvironmentValues {
    @Entry var pageSummary: PageSummary?
}

extension View {
    func pageTitle(_ title: String, summary: String? = nil) -> some View {
        self.navigationTitle(title).modifier(PageSummaryModifier(text: summary ?? title))
    }
}

private struct PageSummaryModifier: ViewModifier {
    let text: String
    @Environment(\.pageSummary) private var summary
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { self.summary?.show(self.text, for: self.id) }
            .onChange(of: self.text) { self.summary?.show($1, for: self.id) }
            .onDisappear { self.summary?.remove(self.id) }
    }
}
