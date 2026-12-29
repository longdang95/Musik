import AppKit
import SwiftUI
import Testing
@testable import Musik

@Suite("Text size fit", .serialized, .tags(.service))
@MainActor
struct TextSizeFitTests {
    @Test("Song numbers and times fit their columns in a skinned table", arguments: TextSize.allCases, [9, 99, 999, 9999])
    func tableColumns(size: TextSize, count: Int) throws {
        let metrics = TextMetrics(size: size)
        let columns = SongTableColumns(SongTableTests.songs(1), rowCount: count)
        let widths = columns.widths(in: 500, metrics: metrics)
        let font = NSFont.monospacedDigitSystemFont(ofSize: metrics.points(12), weight: .regular)
        let (number, time) = try (#require(widths.first), #require(widths.last))
        #expect(Self.width("\(count)", font) <= number - 12)
        #expect(Self.width(size == .standard ? "62:03" : "119:03", font) <= time - 12)
        #expect(widths.reduce(0, +) == 500)
    }

    @Test("A four-digit number fits in Default's rows, which keep their width at Standard", arguments: TextSize.allCases)
    func rowNumber(size: TextSize) {
        let metrics = TextMetrics(size: size)
        let view = { (number: String) in
            NSHostingView(rootView: Text(verbatim: number).font(metrics.font(14)).numberColumn(28, metrics)).fittingSize.width
        }
        #expect(view("7") == metrics.scaled(28))
        if size == .standard {
            #expect(view("1000") == 28)
        } else {
            #expect(view("1000") >= Self.width("1000", .systemFont(ofSize: metrics.points(14))))
        }
    }

    @Test("Sidebar labels fit in every language, on two lines or shrunken")
    func sidebarLabels() throws {
        let resources = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Sources/Musik/Resources").standardized
        let folders = try FileManager.default.contentsOfDirectory(at: resources, includingPropertiesForKeys: nil).filter { $0.pathExtension == "lproj" }
        #expect(folders.count > 10)
        let keys = NavigationItem.allCases.map(\.rawValue)
        let metrics = TextMetrics(size: .largest)
        let largest = SidebarMetrics(.medium, metrics)
        let shrunk = NSFont.systemFont(ofSize: largest.textSize * metrics.minimumScaleFactor)
        let available = 200 - largest.iconWidth - 4 * SidebarMetrics.gap
        for folder in folders {
            let strings = NSDictionary(contentsOf: folder.appending(path: "Localizable.strings")) as? [String: String] ?? [:]
            for label in keys.compactMap({ strings[$0] }) {
                let words = label.split(separator: " ").map(String.init)
                let onTwoLines = (1 ..< max(words.count, 2)).contains { split in
                    [words.prefix(split), words.dropFirst(split)].allSatisfy { Self.width($0.joined(separator: " "), shrunk) <= available }
                }
                #expect(onTwoLines, "\(folder.lastPathComponent): \(label)")
            }
        }
    }

    @Test("Views outside the four areas keep their lyrics at Standard")
    func miniPlayerLyrics() async {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        var heights: [CGFloat] = []
        for size in [TextSize.standard, .largest] {
            SettingsManager.shared.textSizes = TextSizes(songLists: size, searchResults: size, sidebar: size, queueAndLyrics: size)
            let service = SyncedLyricsService(providers: [])
            let scene = PageScene(skin: nil) { harness, _ in
                harness.player.currentTrack = TestFixtures.makeSong(id: "a")
                harness.client.lyricsResponses["a"] = Lyrics(text: "Placeholder line", source: nil)
                return SimpleLyricsView(client: harness.client, showsHeader: false, preferredWidth: nil).environment(service)
            }
            defer { scene.close() }
            #expect(await scene.settles { scene.element("Placeholder line") != nil })
            heights.append(scene.element("Placeholder line")?.frame.height ?? 0)
        }
        #expect(heights.first == heights.last && heights.first != 0)
    }

    @Test("The headers of the panels and the search messages grow with their area")
    func headers() async {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        SettingsManager.shared.textSizes = TextSizes()
        await AppWindowScene.run(theme: nil) { scene in
            await scene.player.playQueue(TestFixtures.makeSongs(count: 5), startingAt: 0)
            scene.confirm()
            scene.player.showQueue = true
            await Self.expectGrowth(of: ["Up Next", "Clear"], in: scene, area: \.queueAndLyrics)
            scene.player.queueDisplayMode = .sidepanel
            await Self.expectGrowth(of: ["Up Next", "Clear Queue"], in: scene, area: \.queueAndLyrics)
            scene.player.queueDisplayMode = .popup
            scene.player.showQueue = false
            scene.player.showLyrics = true
            await Self.expectGrowth(of: ["Lyrics"], in: scene, area: \.queueAndLyrics)
            scene.player.showLyrics = false
            scene.model.musicRoute = .item(.search)
            await Self.expectGrowth(of: ["Search for your favorite music", "Find songs, albums, artists, and playlists"], in: scene, area: \.searchResults)
        }
    }

    @Test("Load More grows with the page it is on")
    func loadMore() async {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        SettingsManager.shared.textSizes = TextSizes()
        let scene = PageScene(skin: nil) { _, _ in
            LoadMoreFooter(isLoading: true, title: "Load More", loadingTitle: "Loading more...") { await Task.yield() }.textSize(\.songLists)
        }
        defer { scene.close() }
        #expect(await scene.settles { scene.element("Loading more...") != nil })
        let standard = scene.element("Loading more...")?.frame.height ?? 0
        SettingsManager.shared.textSizes.songLists = .largest
        #expect(await scene.settles { (scene.element("Loading more...")?.frame.height ?? 0) > standard * 1.3 })
    }

    private static func expectGrowth(of labels: [String], in scene: AppWindowScene, area: WritableKeyPath<TextSizes, TextSize>) async {
        let height = { (label: String) in
            scene.elements.filter { $0.label == label && $0.frame.minX > 180 && $0.frame.minY > 90 }.map(\.frame.height).max() ?? 0
        }
        #expect(await scene.settles { labels.allSatisfy { height($0) > 0 } }, "\(labels)")
        let standard = labels.map(height)
        SettingsManager.shared.textSizes[keyPath: area] = .largest
        for (label, standard) in zip(labels, standard) {
            #expect(await scene.settles { height(label) > standard * 1.25 }, "\(label): \(standard) to \(height(label))")
        }
        SettingsManager.shared.textSizes = TextSizes()
        #expect(await scene.settles { labels.map(height) == standard })
    }

    private static func width(_ text: String, _ font: NSFont) -> CGFloat {
        NSAttributedString(string: text, attributes: [.font: font]).size().width
    }
}
