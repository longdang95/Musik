import SwiftUI

struct SearchBar: View {
    @Bindable var viewModel: SearchViewModel
    var isFocused: FocusState<Bool>.Binding
    @Environment(\.winampSkin) private var skin
    @Environment(\.pageMetrics) private var metrics

    var body: some View {
        if self.skin == nil || self.viewModel.shouldShowFilters {
            self.content
        }
    }

    private var content: some View {
        VStack(spacing: 12) {
            if self.skin == nil {
                SearchField(viewModel: self.viewModel, isFocused: self.isFocused)
                    .zIndex(1)
            }
            if self.viewModel.shouldShowFilters {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: self.metrics.chipSpacing) {
                        ForEach(SearchFilter.chips) { filter in
                            if let skin {
                                WinampChip(title: filter.displayName, isSelected: self.viewModel.selectedFilter == filter, skin: skin) {
                                    self.viewModel.selectedFilter = filter
                                }
                            } else {
                                self.chip(filter)
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, self.metrics.searchInsets.width)
        .padding(.vertical, self.metrics.searchInsets.height)
    }

    private func chip(_ filter: SearchFilter) -> some View {
        let isSelected = self.viewModel.selectedFilter == filter
        return Button {
            withAnimation(AppAnimation.spring) {
                self.viewModel.selectedFilter = filter
            }
        } label: {
            Text(filter.displayName)
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? AnyShapeStyle(.artworkSystemAccent) : AnyShapeStyle(.artwork(.surface, else: .secondary.opacity(0.2))))
                .foregroundStyle(isSelected ? AnyShapeStyle(.artworkOnAccent) : AnyShapeStyle(.primary))
                .clipShape(.capsule)
        }
        .buttonStyle(.chip)
    }
}
