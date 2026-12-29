import SwiftUI
import Testing
@testable import Musik

@Suite("Panel text size", .serialized, .tags(.service))
@MainActor
struct PanelTextSizeTests {
    @Test("The queue grows with its own area, and keeps the playing song in view", arguments: [QueueDisplayMode.popup, .sidepanel])
    func queue(mode: QueueDisplayMode) async {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        SettingsManager.shared.textSizes = TextSizes()
        await AppWindowScene.run(theme: nil) { scene in
            await scene.player.playQueue(TestFixtures.makeSongs(count: 60), startingAt: 20)
            scene.confirm()
            scene.player.queueDisplayMode = mode
            scene.player.showQueue = true
            #expect(await scene.settles { Self.table(in: scene) != nil })
            Self.table(in: scene)?.scrollRowToVisible(20)
            #expect(await scene.settles { Self.isShown(20, in: scene) })
            let standard = Self.height(ofRow: 20, in: scene)
            SettingsManager.shared.textSizes = TextSizes(songLists: .largest, searchResults: .largest, sidebar: .largest)
            await scene.draws()
            #expect(await scene.settles { Self.height(ofRow: 20, in: scene) == standard })
            for size in [TextSize.largest, .small, .extraLarge] {
                SettingsManager.shared.textSizes.queueAndLyrics = size
                #expect(await scene.settles { Self.height(ofRow: 20, in: scene) == standard - 40 + (40 * size.factor).rounded() })
                #expect(await scene.settles { Self.isShown(20, in: scene) })
            }
            scene.player.showQueue = false
        }
    }

    @Test("Synced lyrics grow, and the current line stays in the middle")
    func lyrics() async throws {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        SettingsManager.shared.textSizes = TextSizes()
        try await AppWindowScene.run(theme: nil) { scene in
            await scene.play("a")
            scene.player.showLyrics = true
            #expect(await scene.settles { scene.hasText("No Lyrics Available") })
            let lyrics = LyricResult.synced(SyncedLyrics(lines: (0 ..< 60).map {
                SyncedLyricLine(timeInMs: $0 <= 25 ? $0 * 400 : $0 * 4000, duration: 400, text: "Line \($0)")
            }, source: "Test"))
            #expect(await scene.settles {
                if scene.services.syncedLyrics.currentLyrics != lyrics {
                    scene.services.syncedLyrics.currentLyrics = lyrics
                }
                return scene.player.currentLyricsLineIndex == 25
            })
            #expect(await scene.settles { Self.isCentered("Line 25", in: scene) })
            let line = scene.element("Line 25")
            let standard = try #require(line).frame.height
            SettingsManager.shared.textSizes.queueAndLyrics = .largest
            #expect(await scene.settles { (scene.element("Line 25")?.frame.height ?? 0) > standard * 1.3 })
            #expect(await scene.settles { Self.isCentered("Line 25", in: scene) })
            scene.player.showLyrics = false
        }
    }

    private static func table(in scene: AppWindowScene) -> NSTableView? {
        scene.views(NSTableView.self).first { $0.numberOfRows == 60 }
    }

    private static func height(ofRow row: Int, in scene: AppWindowScene) -> CGFloat {
        self.table(in: scene)?.rect(ofRow: row).height ?? 0
    }

    private static func isShown(_ row: Int, in scene: AppWindowScene) -> Bool {
        self.table(in: scene).map { $0.visibleRect.insetBy(dx: 0, dy: -1).contains($0.rect(ofRow: row)) } ?? false
    }

    private static func isCentered(_ label: String, in scene: AppWindowScene) -> Bool {
        scene.element(label).map { abs($0.frame.midY - scene.window.frame.midY) < 80 } ?? false
    }
}
