import SwiftUI

struct WinampLibraryToolbar: View {
    let model: MainWindowModel
    let sidebarWidth: CGFloat
    @FocusState private var isSearching: Bool

    var body: some View {
        HStack(spacing: 6) {
            HStack(spacing: 4) {
                self.arrow(String(localized: "Back"), "arrowtriangle.backward.fill", isEnabled: self.model.canGoBack, action: self.model.goBack)
                    .accessibilityIdentifier(AccessibilityID.MainWindow.backButton)
                self.arrow(String(localized: "Forward"), "arrowtriangle.forward.fill", isEnabled: self.model.canGoForward, action: self.model.goForward)
                    .accessibilityIdentifier(AccessibilityID.MainWindow.forwardButton)
            }
            .frame(width: self.sidebarWidth - 6, alignment: .leading)
            SearchField(viewModel: self.model.pages.search, isFocused: self.$isSearching, onSearch: self.model.showSearchResults)
            Button(String(localized: "Search"), action: self.search)
                .winampButton(else: .bordered)
            if self.model.musicRoute == .item(.history) {
                WinampHistoryRefresh(history: self.model.pages.history)
            }
            if self.model.supportsCommandBar {
                Button(String(localized: "Ask AI (⌘K)"), action: self.model.presentCommandBar)
                    .winampButton(else: .bordered)
                    .fixedSize()
                    .help(String(localized: "Open Command Bar (⌘K)"))
                    .accessibilityIdentifier(AccessibilityID.MainWindow.aiButton)
            }
        }
        .frame(height: 20)
        .background { InitialFocus().accessibilityHidden(true) }
        .onChange(of: self.model.musicRoute, initial: true) { _, route in
            self.isSearching = route == .item(.search)
        }
        .onChange(of: self.model.openPath) { old, new in
            if !new.isEmpty, new.count >= old.count {
                self.isSearching = false
            }
        }
        .onChange(of: self.model.searchFocusTrigger) { _, isRequested in
            if isRequested {
                self.isSearching = true
                self.model.searchFocusTrigger = false
            }
        }
    }

    private func arrow(_ title: String, _ systemImage: String, isEnabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 8))
                .frame(width: 8)
        }
        .winampButton(else: .bordered)
        .disabled(!isEnabled)
        .help(title)
        .accessibilityLabel(title)
    }

    private func search() {
        guard !self.model.pages.search.query.isEmpty else {
            self.model.activateSearch()
            return
        }
        self.model.pages.search.search()
        self.model.showSearchResults()
    }
}

private struct WinampHistoryRefresh: View {
    let history: HistoryViewModel

    var body: some View {
        Button(String(localized: "Refresh")) {
            Task { await self.history.refresh() }
        }
        .winampButton(else: .bordered)
        .disabled(self.history.isRefreshingHistory)
        .fixedSize()
    }
}
