import Foundation

struct SkinLibrary {
    static let standard = UITestConfig.isUITestMode || UITestConfig.isRunningUnitTests
        ? Self.temporary
        : SkinLibrary(directory: URL.applicationSupportDirectory.appending(path: "Musik/Skins"))

    static var temporary: SkinLibrary {
        SkinLibrary(directory: URL.temporaryDirectory.appending(path: "Musicc-\(UUID().uuidString)/Skins"))
    }

    let directory: URL

    private var titlesURL: URL {
        self.directory.appending(path: "titles.json")
    }

    func themes() -> [Theme] {
        let titles = self.titles()
        let files = (try? FileManager.default.contentsOfDirectory(at: self.directory, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "wsz" }
            .map { $0.deletingPathExtension().lastPathComponent }
            .filter { $0.hasPrefix(Theme.addedPrefix) }
            .map { self.theme(id: $0, title: titles[$0] ?? $0) }
            .sorted { ($0.name, $0.id) < ($1.name, $1.id) }
    }

    func add(_ archive: Data, title: String) throws -> Theme {
        let theme = self.theme(id: Theme.addedPrefix + UUID().uuidString, title: title)
        try FileManager.default.createDirectory(at: self.directory, withIntermediateDirectories: true)
        do {
            try archive.write(to: self.url(of: theme.id), options: .atomic)
            try self.save(self.titles().merging([theme.id: title]) { $1 })
        } catch {
            try? FileManager.default.removeItem(at: self.url(of: theme.id))
            throw error
        }
        return theme
    }

    func remove(_ theme: Theme) throws {
        let url = self.url(of: theme.id)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
        try? self.save(self.titles().filter { $0.key != theme.id })
    }

    private func theme(id: Theme.ID, title: String) -> Theme {
        Theme(id: id, title: title, credit: nil, skinURL: self.url(of: id))
    }

    private func url(of id: Theme.ID) -> URL {
        self.directory.appending(path: "\(id).wsz")
    }

    private func titles() -> [Theme.ID: String] {
        (try? JSONDecoder().decode([Theme.ID: String].self, from: Data(contentsOf: self.titlesURL))) ?? [:]
    }

    private func save(_ titles: [Theme.ID: String]) throws {
        try JSONEncoder().encode(titles).write(to: self.titlesURL, options: .atomic)
    }
}
