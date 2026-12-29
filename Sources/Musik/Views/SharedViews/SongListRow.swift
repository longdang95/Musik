import SwiftUI

struct SongListRow: View {
    enum Density {
        case compact
        case regular

        var thumbnailSize: CGFloat {
            self == .compact ? 40 : 44
        }

        var albumWidth: CGFloat {
            self == .compact ? 150 : 180
        }

        var verticalPadding: CGFloat {
            self == .compact ? 8 : 10
        }
    }

    let song: Song
    let number: Int
    let density: Density
    let client: any YTMusicClientProtocol
    let play: () -> Void
    @Environment(AuthService.self) private var authService
    @Environment(\.textMetrics) private var metrics

    var body: some View {
        HoverObservingRow { isHovered in
            let like = LikeButton(song: self.song, isRowHovered: isHovered, allowsActions: self.authService.hasPersonalAccount)
            Button(action: self.play) {
                SongTableLabel(song: self.song, number: self.number, like: like) { self.standardContent(like: like) }
            }
            .buttonStyle(.plain)
            .songTableHighlight(isShown: isHovered)
        }
        .contextMenu {
            SongContextMenu(song: self.song, client: self.client, play: self.play, showsGoToArtist: false)
        }
    }

    private func standardContent(like: LikeButton) -> some View {
        HStack(spacing: 12) {
            SongThumbnailView(song: self.song, size: self.metrics.scaled(self.density.thumbnailSize), cornerRadius: 4)
            HStack(spacing: 6) {
                Text(self.song.title)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                if self.song.isExplicit {
                    ExplicitBadge()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            self.column(self.song.artistsDisplay, width: 150)
            self.column(self.song.album?.title ?? "", width: self.density.albumWidth)
            like
            Text(self.song.durationDisplay)
                .font(self.metrics.font(12))
                .foregroundStyle(.artworkSecondary)
                .frame(width: self.metrics.scaled(50), alignment: .trailing)
        }
        .font(self.metrics.font(14))
        .padding(.vertical, self.density.verticalPadding)
        .padding(.horizontal, 4)
    }

    private func column(_ text: String, width: CGFloat) -> some View {
        Text(text)
            .foregroundStyle(.artworkSecondary)
            .lineLimit(1)
            .column(width, self.metrics)
    }
}
