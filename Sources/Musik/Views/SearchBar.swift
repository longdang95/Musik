import SwiftUI

struct SearchBar: View {
    @Bindable var viewModel: SearchViewModel
    var isFocused: FocusState<Bool>.Binding
    @Environment(\.winampSkin) private var skin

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
                    HStack(spacing: self.skin == nil ? 8 : 4) {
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
        .padding(.horizontal, self.skin == nil ? 24 : 12)
        .padding(.vertical, self.skin == nil ? 16 : 8)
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
