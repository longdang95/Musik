import SwiftUI

struct PageMetrics {
    struct Playlist {
        let artwork: CGFloat
        let simpleArtwork: CGFloat
        let spacing: CGFloat
        let actionsTop: CGFloat
        let bottom: CGFloat
        let inset: CGFloat
    }

    struct History {
        let inset: CGFloat
        let top: CGFloat
        let bottom: CGFloat
        let iconRadius: CGFloat
    }

    static let standard = PageMetrics(
        inset: DetailContentLayout.horizontalInset, vertical: 24, listVertical: 16, chipSpacing: 8,
        searchInsets: CGSize(width: 24, height: 16), suggestionsTop: 44,
        playlist: Playlist(artwork: 232, simpleArtwork: 220, spacing: 28, actionsTop: 24, bottom: 28, inset: 0),
        history: History(inset: 24, top: 20, bottom: 8, iconRadius: 8)
    )
    static let skinned = PageMetrics(
        inset: 0, vertical: 12, listVertical: 0, chipSpacing: 4,
        searchInsets: CGSize(width: 12, height: 8), suggestionsTop: 20,
        playlist: Playlist(artwork: 120, simpleArtwork: 120, spacing: 16, actionsTop: 12, bottom: 12, inset: 12),
        history: History(inset: 6, top: 10, bottom: 4, iconRadius: 0)
    )

    let inset: CGFloat
    let vertical: CGFloat
    let listVertical: CGFloat
    let chipSpacing: CGFloat
    let searchInsets: CGSize
    let suggestionsTop: CGFloat
    let playlist: Playlist
    let history: History
}

extension EnvironmentValues {
    var pageMetrics: PageMetrics {
        self.winampSkin == nil ? .standard : .skinned
    }
}
