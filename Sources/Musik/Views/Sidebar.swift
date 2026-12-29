import SwiftUI

struct Sidebar: View {
    @Binding var route: MusicRoute?
    let client: any YTMusicClientProtocol
    let select: (MusicRoute) -> Void
    @Environment(AuthService.self) private var authService
    @Environment(PlayerService.self) private var playerService
    @Environment(SidebarPinnedItemsManager.self) private var pinnedItems
    @Environment(PodcastsAvailabilityService.self) private var podcastsAvailability
    @State private var isCreatingPlaylist = false

    var body: some View {
        List {
            SidebarProfileView()
            self.rows([.search, .home], isNested: false)
            CollapsibleSidebarSection(section: .discover) {
                self.rows([.explore, .charts, .moodsAndGenres, .newReleases])
                if self.podcastsAvailability.availability != .unavailable {
                    self.rows([.podcasts])
                }
            }
            if self.authService.hasPersonalAccount {
                CollapsibleSidebarSection(section: .collection) {
                    self.rows([.library, .likedMusic, .history])
                }
                CollapsibleSidebarSection(section: .playlists) {
                    ForEach(self.pinnedItems.items) { item in
                        self.row(item.title, item.systemImage, route: .pinned(item))
                            .contextMenu { self.pinnedMenu(item) }
                    }
                    .onMove { self.pinnedItems.move(from: $0, to: $1) }
                } accessory: {
                    self.createPlaylistButton
                }
            }
        }
        .sidebarSurface()
        .accessibilityIdentifier(AccessibilityID.Sidebar.container)
        .winampScrollBar()
        .textSize(\.sidebar)
    }

    private func rows(_ items: [NavigationItem], isNested: Bool = true) -> some View {
        ForEach(items) { item in
            self.row(item.displayName, item.icon, route: .item(item), isNested: isNested)
                .accessibilityIdentifier(item.accessibilityID)
        }
    }

    private func row(_ title: String, _ systemImage: String, route: MusicRoute, isNested: Bool = true) -> some View {
        MusikSidebarRow(title: title, systemImage: systemImage, isSelected: self.route == route, isNested: isNested) {
            self.select(route)
        }
    }

    @ViewBuilder
    private func pinnedMenu(_ item: SidebarPinnedItem) -> some View {
        Button(String(localized: "Move Up"), systemImage: "chevron.up") { self.pinnedItems.moveUp(contentId: item.contentId) }
        Button(String(localized: "Move Down"), systemImage: "chevron.down") { self.pinnedItems.moveDown(contentId: item.contentId) }
        Button(String(localized: "Move to Top"), systemImage: "arrow.up.to.line") { self.pinnedItems.moveToTop(contentId: item.contentId) }
        Button(String(localized: "Move to End"), systemImage: "arrow.down.to.line") { self.pinnedItems.moveToEnd(contentId: item.contentId) }
        Divider()
        Button(String(localized: "Remove from Sidebar"), systemImage: "sidebar.left", role: .destructive) {
            if case let .pinned(selected) = self.route, selected.contentId == item.contentId {
                self.route = nil
            }
            self.pinnedItems.remove(contentId: item.contentId)
        }
    }

    @ViewBuilder
    private var createPlaylistButton: some View {
        if self.isCreatingPlaylist {
            ProgressView()
                .controlSize(.mini)
                .frame(width: 26, height: 24)
        } else {
            Button(action: self.createPlaylist) {
                SidebarHeaderIcon(systemImage: "plus")
            }
            .buttonStyle(SidebarPressStyle())
            .accessibilityLabel(String(localized: "Create Playlist"))
            .help(String(localized: "Create Playlist"))
        }
    }

    private func createPlaylist() {
        guard !self.isCreatingPlaylist else { return }
        let owner = self.playerService.library.accountMutationOwner
        SongActionsHelper.presentCreatePlaylistDialog(
            informativeText: "Create a new playlist.",
            request: SongActionsHelper.PlaylistCreationRequest(
                client: self.client,
                videoIds: [],
                whileValid: { self.playerService.acceptsAccountMutationOwner(owner) }
            ),
            onWillCreate: {
                guard !self.isCreatingPlaylist else { return false }
                self.isCreatingPlaylist = true
                return true
            },
            completion: { result in
                self.isCreatingPlaylist = false
                guard self.playerService.acceptsAccountMutationOwner(owner) else { return }
                switch result {
                case let .success(playlist):
                    let item = SidebarPinnedItem.from(playlist)
                    self.pinnedItems.add(item)
                    self.select(.pinned(item))
                case let .failure(failure):
                    SongActionsHelper.presentPlaylistCreationError(failure)
                }
            }
        )
    }
}
