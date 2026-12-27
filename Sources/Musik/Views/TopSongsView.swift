import SwiftUI

struct TopSongsView: View {
    @State private var viewModel: PagedViewModel<Song>
    @Environment(PlayerService.self) private var playerService
    @Environment(\.winampSkin) private var skin

    init(viewModel: PagedViewModel<Song>) {
        self._viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        PagedDetailPage(viewModel: self.viewModel, loadingMessage: String(localized: "Loading songs...")) { songs in
            ScrollView {
                LazyVStack(spacing: 0, pinnedViews: .sectionHeaders) {
                    SongTable(SongTableColumns(songs)) {
                        ForEach(Array(songs.enumerated()), id: \.offset) { index, song in
                            SongListRow(song: song, number: index + 1, density: .regular, client: self.viewModel.client) {
                                Task { await self.playerService.playQueue(songs, startingAt: index) }
                            }
                            if index < songs.count - 1 {
                                SongRowDivider(inset: 56)
                            }
                        }
                    }
                }
                .padding(.vertical, self.skin == nil ? 16 : 0)
                .padding(.horizontal, self.skin == nil ? DetailContentLayout.horizontalInset : 0)
            }
            .winampScrollBar()
        }
    }
}
