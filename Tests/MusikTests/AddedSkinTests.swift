import Foundation
import Testing
@testable import Musik

@Suite(.serialized, .tags(.service))
@MainActor
struct AddedSkinTests {
    private static let red = SkinColor(red: 255, green: 0, blue: 0)
    private static let mainWindow = SkinFixture.bitmap(width: 275, height: 116, color: Self.red)

    @Test("An added skin keeps its file name, works without the original file and survives a relaunch")
    func add() async throws {
        try await self.withEnvironment { environment in
            let store = environment.makeStore()
            let file = try environment.file("My Skin.wsz", SkinFixture.archive([("main.bmp", Self.mainWindow)]))
            let added = try await store.add(file)
            try FileManager.default.removeItem(at: file)

            #expect(store.themes.last == added)
            #expect(added.name == "My Skin")
            #expect(added.isAdded)
            #expect(store.selected == .standard)
            await store.select(added)

            let relaunched = environment.makeStore()
            #expect(relaunched.selected.name == "My Skin")
            #expect(try SkinFixture.color(in: relaunched.activeSkin?.sheet(.main), x: 10, y: 10) == Self.red)
            #expect(try SkinFixture.color(in: relaunched.activeSkin?.sheet(.transport), x: 33, y: 9) == SkinColor(hex: "97A8B9"))
        }
    }

    @Test("Two skins with the same file name are kept apart")
    func sameName() async throws {
        try await self.withEnvironment { environment in
            let store = environment.makeStore()
            let blue = SkinColor(red: 0, green: 0, blue: 255)
            for color in [Self.red, blue] {
                let main = SkinFixture.bitmap(width: 275, height: 116, color: color)
                try await store.add(environment.file("Same.wsz", SkinFixture.archive([("main.bmp", main)])))
            }
            let added = environment.makeStore().themes.filter(\.isAdded)
            var colors: [SkinColor] = []
            for theme in added {
                try await colors.append(SkinFixture.color(in: store.skin(for: theme)?.sheet(.main), x: 10, y: 10))
            }
            #expect(added.map(\.name) == ["Same", "Same"])
            #expect(Set(colors) == [Self.red, blue])
        }
    }

    @Test("Removing the selected skin deletes its file and returns to Default")
    func removeSelected() async throws {
        try await self.withEnvironment { environment in
            let store = environment.makeStore()
            let added = try await store.add(environment.file("Skin.wsz", SkinFixture.archive([("main.bmp", Self.mainWindow)])))
            await store.select(added)
            try store.remove(added)

            #expect(store.selected == .standard)
            #expect(store.activeSkin == nil)
            #expect(!store.themes.contains(added))
            #expect(try environment.storedSkins().isEmpty)
            #expect(environment.makeStore().themes == store.themes)
        }
    }

    @Test("Removing another skin keeps the selection")
    func removeOther() async throws {
        try await self.withEnvironment { environment in
            let store = environment.makeStore()
            let archive = SkinFixture.archive([("main.bmp", Self.mainWindow)])
            let kept = try await store.add(environment.file("Kept.wsz", archive))
            let removed = try await store.add(environment.file("Removed.wsz", archive))
            await store.select(kept)
            try store.remove(removed)
            #expect(store.selected == kept)
            #expect(environment.makeStore().selected == kept)
        }
    }

    @Test("An incomplete skin borrows its own volume images for balance, then Winamp Classic's images")
    func incompleteSkin() async throws {
        let volume = SkinFixture.bitmap(width: 68, height: 433, color: Self.red)
        let archive = SkinFixture.archive([("main.bmp", Self.mainWindow), ("volume.bmp", volume), ("text.bmp", Data("BM".utf8))])
        try await self.withEnvironment { environment in
            let store = environment.makeStore()
            let skin = try await store.skin(for: store.add(environment.file("Old.wsz", archive)))
            let classic = try await store.skin(for: #require(store.themes.first { $0.id == Theme.winampClassicID }))
            #expect(try SkinFixture.color(in: skin?.sheet(.balance), x: 20, y: 5) == Self.red)
            #expect(try SkinFixture.color(in: skin?.sheet(.transport), x: 33, y: 9) == SkinColor(hex: "97A8B9"))
            #expect(skin?.sheet(.text) === classic?.sheet(.text))
        }
    }

    @Test("Other files in the skin folder aren't listed")
    func strayFiles() async throws {
        try await self.withEnvironment { environment in
            let added = try await environment.makeStore().add(environment.file("Skin.wsz", SkinFixture.archive([Self.main])))
            try Data("x".utf8).write(to: environment.library.directory.appending(path: "added-notes.txt"))
            #expect(environment.makeStore().themes.filter(\.isAdded) == [added])
        }
    }

    @Test("A stored skin that was damaged later can't be chosen but can be removed")
    func damagedLater() async throws {
        try await self.withEnvironment { environment in
            let added = try await environment.makeStore().add(environment.file("Skin.wsz", SkinFixture.archive([Self.main])))
            try Data("damaged".utf8).write(to: #require(added.skinURL))
            let store = environment.makeStore()
            await store.loadPreviews()
            #expect(!store.isUsable(added))
            try store.remove(added)
            #expect(store.themes.filter(\.isAdded).isEmpty)
            #expect(try environment.storedSkins().isEmpty)
        }
    }

    @Test("Built-in themes can't be removed")
    func builtInThemesStay() async throws {
        try await self.withEnvironment { environment in
            let store = environment.makeStore()
            let themes = store.themes
            for theme in themes {
                await store.select(theme)
                #expect(!theme.isAdded)
                try store.remove(theme)
                #expect(store.selected == theme)
            }
            #expect(store.themes == themes)
            #expect(environment.makeStore().themes == themes)
        }
    }

    @Test("A compressed skin with other files in it is accepted")
    func compressedSkin() async throws {
        let packed = try Self.deflate(Self.mainWindow)
        let archive = SkinFixture.archive([
            .init(name: "Skin/", contents: Data(), mode: 0o040755),
            .init(name: "Skin/main.bmp", contents: Self.mainWindow, packed: packed, mode: 0o100644),
            .init(name: "Skin/readme.txt", contents: Data("Thanks".utf8)),
        ])
        try await self.withEnvironment { environment in
            let store = environment.makeStore()
            let added = try await store.add(environment.file("Skin.wsz", archive))
            #expect(try await SkinFixture.color(in: store.skin(for: added)?.sheet(.main), x: 10, y: 10) == Self.red)
        }
    }

    @Test("Files that aren't readable archives are rejected")
    func unreadableFiles() async throws {
        let main = SkinFixture.Member(name: "main.bmp", contents: Self.mainWindow)
        let whole = SkinFixture.archive([main])
        var (damaged, encrypted, misdeclared) = (main, main, main)
        damaged.checksum = 1
        encrypted.flags = 1
        misdeclared.packed = try Self.deflate(Self.mainWindow)
        misdeclared.size = 100
        try await self.expectRejected(Data(), .unreadableArchive)
        try await self.expectRejected(Data("not an archive".utf8), .unreadableArchive)
        try await self.expectRejected(whole.prefix(whole.count / 2), .unreadableArchive)
        for member in [damaged, encrypted, misdeclared] {
            try await self.expectRejected(SkinFixture.archive([member]), .unreadableArchive)
        }
    }

    @Test("Files over 20 MB are rejected")
    func oversizedFile() async throws {
        try await self.expectRejected(Data(count: 20_000_001), .fileTooLarge)
    }

    @Test("Skins that declare more than 64 MB unpacked are rejected")
    func oversizedDeclaration() async throws {
        let half = SkinFixture.Member(name: "a.txt", contents: Data(), packed: Data([3, 0]), size: 32_000_000)
        let other = SkinFixture.Member(name: "b.txt", contents: Data(), packed: Data([3, 0]), size: 32_000_000)
        try await self.expectRejected(SkinFixture.archive([Self.main, half, other]), .contentsTooLarge)
    }

    @Test("Skins that unpack to more than 64 MB are rejected although they declare less")
    func understatedSize() async throws {
        let packed = try Self.deflate(Data(count: 64_000_000))
        let bomb = SkinFixture.Member(name: "readme.txt", contents: Data(), packed: packed, size: 10)
        try await self.expectRejected(SkinFixture.archive([Self.main, bomb]), .contentsTooLarge)
    }

    @Test("Files that share compressed data are rejected")
    func overlappingFiles() async throws {
        var archive = SkinFixture.archive([Self.main, .init(name: "a.txt", contents: Data("a".utf8))])
        let directory = try #require(archive.range(of: Data("PK\u{1}\u{2}".utf8), options: .backwards))
        archive.replaceSubrange(directory.lowerBound + 42 ..< directory.lowerBound + 46, with: Data(count: 4))
        try await self.expectRejected(archive, .unreadableArchive)
    }

    @Test("Paths that leave the skin are rejected", arguments: [
        "../evil.txt", "Skin/../../evil.txt", "/tmp/evil.txt", "..\\evil.txt", "C:\\evil.txt", "\\\\server\\evil.txt", "",
    ])
    func unsafePaths(name: String) async throws {
        let evil = SkinFixture.Member(name: name, contents: Data("evil".utf8))
        try await self.expectRejected(SkinFixture.archive([Self.main, evil]), .unsafeContents)
    }

    @Test("Links and other special files are rejected", arguments: [0o120777, 0o020666, 0o010644])
    func links(mode: Int) async throws {
        let link = SkinFixture.Member(name: "text.bmp", contents: Data("/etc/passwd".utf8), mode: mode)
        try await self.expectRejected(SkinFixture.archive([Self.main, link]), .unsafeContents)
    }

    @Test("Nested archives are rejected by name and by contents", arguments: [
        ("more.ZIP", "x"), ("old.wsz", "x"), ("text.bmp", "PK\u{3}\u{4}"), ("readme.txt", "Rar!\u{1A}\u{7}"),
    ])
    func nestedArchives(name: String, contents: String) async throws {
        let nested = SkinFixture.Member(name: name, contents: Data(contents.utf8))
        try await self.expectRejected(SkinFixture.archive([Self.main, nested]), .unsafeContents)
    }

    @Test("Images with huge dimensions are rejected", arguments: ["main.bmp", "text.bmp"])
    func hugeImages(name: String) async throws {
        var image = Self.mainWindow
        image.replaceSubrange(18 ..< 26, with: Data([0x50, 0xC3, 0, 0, 0x50, 0xC3, 0, 0]))
        let files = [("main.bmp", Self.mainWindow)].filter { $0.0 != name } + [(name, image)]
        try await self.expectRejected(SkinFixture.archive(files), .imageTooLarge)
    }

    @Test("A skin without a usable main window image is rejected")
    func missingMainWindow() async throws {
        try await self.expectRejected(SkinFixture.archive([("titlebar.bmp", Self.mainWindow)]), .missingMainWindow)
        try await self.expectRejected(SkinFixture.archive([("main.bmp", Data("GIF89a".utf8))]), .missingMainWindow)
    }

    @Test("Modern skins are rejected by name and by contents")
    func modernSkins() async throws {
        try await self.expectRejected(Data("anything".utf8), .modernSkin, name: "Modern.WAL")
        try await self.expectRejected(SkinFixture.archive([("Modern/skin.xml", Data("<xml/>".utf8))]), .modernSkin)
    }

    @Test("A missing file and a folder are rejected")
    func notAFile() async throws {
        try await self.withEnvironment { environment in
            let store = environment.makeStore()
            let missing = try environment.file("Skin.wsz", Data())
            try FileManager.default.removeItem(at: missing)
            await #expect(throws: (any Error).self) { try await store.add(missing) }
            await #expect(throws: (any Error).self) { try await store.add(URL.temporaryDirectory) }
            #expect(!environment.hasStorage)
        }
    }

    @Test("Nothing is left behind when the skin can't be stored")
    func storageFailure() async throws {
        try await self.withEnvironment { environment in
            let store = environment.makeStore()
            let titles = environment.library.directory.appending(path: "titles.json/blocked")
            try FileManager.default.createDirectory(at: titles, withIntermediateDirectories: true)
            let file = try environment.file("Skin.wsz", SkinFixture.archive([Self.main]))
            await #expect(throws: (any Error).self) { try await store.add(file) }
            #expect(try environment.storedSkins().isEmpty)
            #expect(store.themes == environment.makeStore().themes)
        }
    }

    private static var main: SkinFixture.Member {
        .init(name: "main.bmp", contents: self.mainWindow)
    }

    private static func deflate(_ data: Data) throws -> Data {
        try (data as NSData).compressed(using: .zlib) as Data
    }

    private func expectRejected(_ contents: Data, _ error: SkinError, name: String = "Skin.wsz") async throws {
        try await self.withEnvironment { environment in
            let store = environment.makeStore()
            let themes = store.themes
            try await store.select(#require(themes.last))
            let file = try environment.file(name, contents)
            await #expect(throws: error) { try await store.add(file) }
            #expect(store.themes == themes)
            #expect(store.selected == themes.last)
            #expect(!environment.hasStorage)
        }
    }

    private func withEnvironment(_ body: (Environment) async throws -> Void) async throws {
        let environment = try Environment()
        defer { environment.tearDown() }
        try await body(environment)
    }
}

@MainActor
private struct Environment {
    private let isolated: IsolatedSettings
    private let directory = URL.temporaryDirectory.appending(path: "musik-\(UUID().uuidString)")

    init() throws {
        self.isolated = try IsolatedSettings()
        try FileManager.default.createDirectory(at: self.directory, withIntermediateDirectories: true)
    }

    var hasStorage: Bool {
        FileManager.default.fileExists(atPath: self.library.directory.path)
    }

    var library: SkinLibrary {
        SkinLibrary(directory: self.directory.appending(path: "Library"))
    }

    func makeStore() -> ThemeStore {
        ThemeStore(settings: self.isolated.make(), library: self.library)
    }

    func file(_ name: String, _ contents: Data) throws -> URL {
        let url = self.directory.appending(path: name)
        try contents.write(to: url)
        return url
    }

    func storedSkins() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: self.library.directory.path).filter { $0.hasSuffix(".wsz") }
    }

    func tearDown() {
        self.isolated.tearDown()
        try? FileManager.default.removeItem(at: self.directory)
    }
}
