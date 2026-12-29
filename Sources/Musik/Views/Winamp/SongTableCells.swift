import SwiftUI

struct SongTableCells<ArtistCell: View>: View {
    let table: SongTableStyle
    let song: Song
    let number: Int
    let like: LikeButton
    var isVideo = false
    @ViewBuilder let artist: () -> ArtistCell
    @Environment(PlayerService.self) private var playerService
    @Environment(\.textMetrics) private var metrics

    var body: some View {
        let isCurrent = self.playerService.currentTrack?.videoId == self.song.videoId
        SongTableRowLayout(columns: self.table.columns, metrics: self.metrics) {
            ForEach(self.table.columns.columns, id: \.self) { column in
                self.cell(column, isCurrent: isCurrent)
                    .lineLimit(1)
                    .padding(.horizontal, SongTableColumns.padding)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: column == .time ? .trailing : .leading)
            }
        }
        .font(self.metrics.font(12))
        .foregroundStyle(.songTable(\.secondaryText, else: .artworkSecondary))
    }

    @ViewBuilder
    private func cell(_ column: SongTableColumns.Column, isCurrent: Bool) -> some View {
        switch column {
        case .number:
            self.numberCell(isCurrent: isCurrent)
        case .title:
            self.titleCell(isCurrent: isCurrent)
        case .artist:
            self.artist()
        case .album:
            Text(self.song.album?.title ?? "").allowsHitTesting(false)
        case .time:
            Text(self.song.durationDisplay).monospacedDigit().allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private func numberCell(isCurrent: Bool) -> some View {
        if isCurrent {
            Image(systemName: self.playerService.isPlaying ? "play.fill" : "pause.fill")
                .font(self.metrics.font(9))
                .foregroundStyle(.songTable(\.currentText, else: .artworkAccent))
                .accessibilityLabel(Text(String(localized: "Now Playing")))
                .allowsHitTesting(false)
        } else {
            Text(verbatim: "\(self.number)")
                .monospacedDigit()
                .accessibilityHidden(true)
                .allowsHitTesting(false)
        }
    }

    private func titleCell(isCurrent: Bool) -> some View {
        HStack(spacing: 6) {
            Group {
                Text(self.song.title)
                    .foregroundStyle(.songTable(isCurrent ? \.currentText : \.text, else: .primary))
                    .accessibilityHidden(!self.like.isNestedInButton)
                if self.isVideo {
                    Image(systemName: "play.rectangle").accessibilityLabel(Text(String(localized: "Video")))
                }
                if self.song.isExplicit {
                    ExplicitBadge()
                }
            }
            .allowsHitTesting(false)
            Spacer(minLength: 0)
            self.like
                .disabled(!self.song.isPlayable)
                .allowsHitTesting(self.like.allowsActions && self.song.isPlayable)
        }
    }
}

struct SongTableLabel<Standard: View>: View {
    let song: Song
    let number: Int
    let like: LikeButton
    var artist: String?
    var isVideo = false
    @ViewBuilder let standard: () -> Standard
    @Environment(\.songTable) private var table

    var body: some View {
        Group {
            if let table {
                SongTableCells(table: table, song: self.song, number: self.number, like: self.like, isVideo: self.isVideo) {
                    Text(self.artist ?? self.song.artistsDisplay)
                }
            } else {
                self.standard()
            }
        }
        .contentShape(Rectangle())
    }
}

struct SongTableItemCells: View {
    let table: SongTableStyle
    let symbol: String
    let title: String
    let detail: String
    @Environment(\.textMetrics) private var metrics

    var body: some View {
        SongTableRowLayout(columns: self.table.columns, metrics: self.metrics) {
            Group {
                Image(systemName: self.symbol).font(self.metrics.font(10)).accessibilityHidden(true)
                Text(self.title).foregroundStyle(.songTable(\.text, else: .primary))
                Text(self.detail)
            }
            .lineLimit(1)
            .padding(.horizontal, SongTableColumns.padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .font(self.metrics.font(12))
        .foregroundStyle(.songTable(\.secondaryText, else: .artworkSecondary))
    }
}

struct SongTableTextStyle: ShapeStyle {
    let color: KeyPath<WinampWindowColors.List, SkinColor> & Sendable
    let fallback: AnyShapeStyle

    func resolve(in environment: EnvironmentValues) -> AnyShapeStyle {
        guard let table = environment.songTable else { return self.fallback }
        return AnyShapeStyle(Color(cgColor: table.colors.list[keyPath: self.color].cgColor))
    }
}

extension ShapeStyle where Self == SongTableTextStyle {
    static func songTable(_ color: KeyPath<WinampWindowColors.List, SkinColor> & Sendable, else fallback: some ShapeStyle) -> SongTableTextStyle {
        SongTableTextStyle(color: color, fallback: AnyShapeStyle(fallback))
    }
}

struct SongRowDivider: View {
    let inset: CGFloat
    let content: CGFloat
    @Environment(\.songTable) private var table
    @Environment(\.textMetrics) private var metrics

    var body: some View {
        if self.table == nil {
            ArtworkDivider().padding(.leading, self.inset + self.metrics.scaled(self.content))
        }
    }
}

extension View {
    func songTableHighlight(isShown: Bool) -> some View {
        self.modifier(SongTableHighlight(isShown: isShown))
    }
}

private struct SongTableHighlight: ViewModifier {
    let isShown: Bool
    @Environment(\.songTable) private var table

    func body(content: Content) -> some View {
        if let table {
            content.background(self.isShown ? Color(cgColor: table.colors.list.selection.cgColor) : .clear)
        } else {
            content
        }
    }
}
