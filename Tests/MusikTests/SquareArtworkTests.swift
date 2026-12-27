import AppKit
import SwiftUI
import Testing
@testable import Musik

@Suite("Square artwork", .serialized, .tags(.service))
@MainActor
struct SquareArtworkTests {
    enum Artwork: CaseIterable {
        case card
        case artist
        case thumbnail
        case favorite
    }

    @Test("Artwork gets square corners and a border in the skin's divider color, and stays rounded in Default", arguments: Artwork.allCases)
    func corners(artwork: Artwork) async throws {
        let skin = try await SkinFixture.bundled()
        let square = try Self.pixels(of: artwork, skin: skin)
        #expect(square[SkinPoint(x: 0, y: 0)] == skin.windowColors.divider)
        #expect(square[SkinPoint(x: 2, y: 1)] != SkinColor(0xFFFFFF))
        #expect(artwork == .favorite || square[SkinPoint(x: 2, y: 1)] == square[SkinPoint(x: 2, y: 24)])
        #expect(try Self.pixels(of: artwork, skin: nil)[SkinPoint(x: 0, y: 0)] == SkinColor(0xFFFFFF))
    }

    @Test("A Home card already on screen follows a change of skin")
    func homeCard() async throws {
        let skin = try await SkinFixture.bundled()
        let cell = HomeItemCell(frame: .zero)
        for skin in [nil, skin, nil] {
            cell.configure(Self.homeCard(skin: skin))
            cell.layoutSubtreeIfNeeded()
            let layers = (cell.layer?.sublayers ?? []).flatMap { $0.sublayers ?? [] }
            let artwork = try #require(layers.first(where: \.masksToBounds) as CALayer?)
            #expect(artwork.cornerRadius == (skin == nil ? 8 : 0))
            #expect(artwork.borderWidth == (skin == nil ? 0 : 1))
            if let skin {
                #expect(artwork.borderColor == skin.windowColors.divider.cgColor)
            }
        }
    }

    private static func homeCard(skin: WinampSkin?) -> HomeItemCard {
        var environment = EnvironmentValues()
        environment.winampSkin = skin
        return HomeItemCard(item: .song(TestFixtures.makeSong()), rank: nil, allowsLikeActions: false, playlistPlayAction: nil, environment: environment)
    }

    private static func pixels(of artwork: Artwork, skin: WinampSkin?) throws -> SkinBitmap {
        let renderer = ImageRenderer(content: Self.view(artwork).environment(\.winampSkin, skin).background(.white))
        return try #require(renderer.cgImage.flatMap(SkinBitmap.init))
    }

    @ViewBuilder
    private static func view(_ artwork: Artwork) -> some View {
        switch artwork {
        case .card: MediaCard(title: "Example", thumbnailURL: nil, placeholder: "music.note")
        case .artist: MediaCard(title: "Example", thumbnailURL: nil, placeholder: "person", isCircular: true)
        case .thumbnail: SongThumbnailView(song: TestFixtures.makeSong())
        case .favorite: FavoriteItemCard(item: .from(TestFixtures.makeAlbum()), onTap: { _ = artwork })
        }
    }
}
