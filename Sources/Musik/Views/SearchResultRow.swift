import SwiftUI

struct SearchResultRow: View {
    let item: SearchResultItem
    let index: Int
    let client: any YTMusicClientProtocol
    let navigate: ContextMenuNavigate
    let open: () -> Void
    @Environment(AuthService.self) private var authService
    @Environment(\.songTable) private var table
    @Environment(\.textMetrics) private var metrics

    var body: some View {
        HoverObservingRow { isHovered in
            Button(action: self.open) {
                self.label(isHovered: isHovered)
            }
            .buttonStyle(.interactiveRow(cornerRadius: 6))
            .songTableHighlight(isShown: isHovered)
            .accessibilityIdentifier(AccessibilityID.Search.resultRow(index: self.index))
        }
        .contextMenu {
            SearchResultItemContextMenu(item: self.item, client: self.client, play: self.open, navigate: self.navigate)
        }
    }

    @ViewBuilder
    private func label(isHovered: Bool) -> some View {
        let like = self.item.song.map { LikeButton(song: $0, isRowHovered: isHovered, allowsActions: self.authService.hasPersonalAccount) }
        if let table, self.item.song == nil {
            SongTableItemCells(
                table: table, symbol: self.placeholderSymbol, title: self.item.title,
                detail: [self.item.resultType, self.item.subtitle].compactMap(\.self).joined(separator: " • ")
            )
            .contentShape(Rectangle())
        } else if let song = self.item.song, let like {
            SongTableLabel(song: song, number: self.index + 1, like: like, isVideo: self.item.isVideo) { self.standardLabel(like: like) }
        } else {
            self.standardLabel(like: nil).contentShape(Rectangle())
        }
    }

    private func standardLabel(like: LikeButton?) -> some View {
        let side = self.metrics.scaled(48)
        return HStack(spacing: 12) {
            CachedAsyncImage(url: self.item.thumbnailURL?.highQualityThumbnailURL, targetSize: CGSize(width: side, height: side)) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Rectangle()
                    .fill(.quaternary)
                    .overlay { Image(systemName: self.placeholderSymbol).foregroundStyle(.artworkSecondary) }
            }
            .frame(width: side, height: side)
            .artworkShape(cornerRadius: self.item.usesCircularThumbnail ? side / 2 : 6)
            self.labels
            Spacer()
            like
            if self.item.videoId != nil {
                Image(systemName: "play.circle")
                    .font(self.metrics.font(.title2))
                    .foregroundStyle(.artworkSecondary)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 8)
    }

    private var labels: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(self.item.title)
                    .font(self.metrics.font(14))
                    .lineLimit(1)
                if self.item.song?.isExplicit == true {
                    ExplicitBadge()
                }
            }
            HStack(spacing: 4) {
                Text(self.item.resultType)
                    .foregroundStyle(.artworkSecondary)
                if let subtitle = self.item.subtitle {
                    Text(String(localized: "•"))
                        .foregroundStyle(.artworkTertiary)
                    Text(subtitle)
                        .foregroundStyle(.artworkSecondary)
                        .lineLimit(1)
                }
            }
            .font(self.metrics.font(11))
        }
    }

    private var placeholderSymbol: String {
        switch self.item {
        case .song: "music.note"
        case .video: "play.rectangle"
        case .album: "square.stack"
        case .audiobook: "books.vertical"
        case .artist: "person"
        case .profile: "person.crop.circle"
        case .playlist: "music.note.list"
        case .podcastShow: "mic.fill"
        case .podcastEpisode: "mic.badge.plus"
        }
    }
}

extension SearchResultItem {
    var song: Song? {
        switch self {
        case let .song(song), let .video(song): song
        default: nil
        }
    }

    var isVideo: Bool {
        if case .video = self {
            true
        } else {
            false
        }
    }
}
