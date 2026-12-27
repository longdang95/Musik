import SwiftUI

struct SearchField: View {
    @Bindable var viewModel: SearchViewModel
    var isFocused: FocusState<Bool>.Binding
    var onSearch: (() -> Void)?
    @Environment(\.winampSkin) private var skin
    @Environment(\.pageMetrics) private var metrics
    @State private var selectedSuggestion = -1

    private var suggestions: [SearchSuggestion] {
        Array(self.viewModel.suggestions.prefix(7))
    }

    var body: some View {
        self.field
            .overlay(alignment: .top) {
                if self.viewModel.showSuggestions {
                    self.suggestionList
                        .padding(.top, self.metrics.suggestionsTop)
                }
            }
            .onChange(of: self.viewModel.query) { _, _ in
                self.selectedSuggestion = -1
                self.viewModel.fetchSuggestions()
            }
            .onChange(of: self.viewModel.suggestions) { _, _ in
                self.selectedSuggestion = -1
            }
    }

    private var field: some View {
        let title = String(localized: "Search songs, albums, artists...")
        let prompt = self.skin.map { Text(title).foregroundStyle(Color(cgColor: $0.windowColors.list.secondaryText.cgColor)) }
        return HStack {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.artworkSecondary)
            TextField(title, text: self.$viewModel.query, prompt: prompt)
                .textFieldStyle(.plain)
                .focused(self.isFocused)
                .onSubmit(self.submit)
                .onKeyPress(.downArrow) { self.moveSelection(by: 1) }
                .onKeyPress(.upArrow) { self.moveSelection(by: -1) }
                .onKeyPress(.escape) {
                    guard self.viewModel.showSuggestions else { return .ignored }
                    self.viewModel.clearSuggestions()
                    return .handled
                }
                .accessibilityIdentifier(AccessibilityID.Search.searchField)
            if !self.viewModel.query.isEmpty {
                Button {
                    self.viewModel.clear()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.artworkSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Clear search"))
                .accessibilityIdentifier(AccessibilityID.Search.clearButton)
            }
        }
        .modifier(SearchFieldSurface())
    }

    private func submit() {
        HapticService.success()
        if self.viewModel.suggestions.indices.contains(self.selectedSuggestion) {
            self.viewModel.selectSuggestion(self.viewModel.suggestions[self.selectedSuggestion])
        } else {
            self.viewModel.search()
        }
        self.onSearch?()
    }

    private func moveSelection(by step: Int) -> KeyPress.Result {
        guard self.viewModel.showSuggestions else { return .ignored }
        self.selectedSuggestion = min(max(self.selectedSuggestion + step, -1), self.viewModel.suggestions.count - 1)
        return .handled
    }

    private var suggestionList: some View {
        VStack(spacing: 0) {
            ForEach(Array(self.suggestions.enumerated()), id: \.element.id) { index, suggestion in
                self.suggestionRow(suggestion, index: index)
                if index < self.suggestions.count - 1 {
                    Divider()
                        .padding(.leading, 40)
                }
            }
        }
        .modifier(SuggestionSurface())
        .accessibilityIdentifier(AccessibilityID.Search.suggestionsContainer)
    }

    private func suggestionRow(_ suggestion: SearchSuggestion, index: Int) -> some View {
        Button {
            self.viewModel.selectSuggestion(suggestion)
            self.onSearch?()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundStyle(.artworkSecondary)
                    .frame(width: 16)
                Text(suggestion.query)
                    .font(.system(size: 13))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "arrow.up.left")
                    .font(.system(size: 10))
                    .foregroundStyle(.artworkTertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(index == self.selectedSuggestion ? AnyShapeStyle(.artworkSystemAccent.opacity(0.15)) : AnyShapeStyle(.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(AccessibilityID.Search.suggestion(index: index))
    }
}

private struct SearchFieldSurface: ViewModifier {
    @Environment(\.winampSkin) private var skin

    func body(content: Content) -> some View {
        if let skin {
            content
                .font(.system(size: 11.5))
                .foregroundStyle(Color(cgColor: skin.windowColors.list.text.cgColor))
                .padding(.horizontal, 6)
                .frame(height: 18)
                .winampBox(skin)
        } else {
            content
                .padding(10)
                .compatGlass(in: .capsule)
        }
    }
}

private struct SuggestionSurface: ViewModifier {
    @Environment(\.winampSkin) private var skin

    func body(content: Content) -> some View {
        if let skin {
            content
                .foregroundStyle(Color(cgColor: skin.windowColors.list.text.cgColor))
                .winampBox(skin)
        } else {
            content
                .compatGlass(in: .rect(cornerRadius: 8))
                .shadow(color: .black.opacity(0.15), radius: 8, x: 0, y: 4)
        }
    }
}

private extension View {
    func winampBox(_ skin: WinampSkin) -> some View {
        self
            .background(Color(cgColor: skin.windowColors.list.background.cgColor))
            .border(Color(cgColor: skin.windowColors.divider.cgColor))
    }
}
