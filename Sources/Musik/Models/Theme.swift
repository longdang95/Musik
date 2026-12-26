import Foundation

struct Theme: Identifiable, Hashable {
    static let standard = Theme(id: "default", title: nil, credit: nil, skinURL: nil)

    static let winampClassicID = "winamp-classic"
    static let addedPrefix = "added-"

    static let builtInSkins: [Theme] = [
        Self.builtIn(
            id: "winamp5-classified", title: "Winamp5 Classified",
            credit: "Sven Kistner, Zarko Jovic, GuidoD, Wildrose-Wally", file: "Winamp5_Classified_v5.5"
        ),
        Self.builtIn(
            id: "winamp3-classified", title: "Winamp3 Classified",
            credit: "Steve Gedikian, John Slegers, PeterPan, Wildrose-Wally", file: "Winamp3_Classified_v5.5"
        ),
        Self.builtIn(id: winampClassicID, title: "Winamp Classic", credit: "Nullsoft", file: "base-2.91"),
    ].compactMap(\.self)

    let id: String
    let title: String?
    let credit: String?
    let skinURL: URL?

    var name: String {
        self.title ?? String(localized: "Default")
    }

    var isAdded: Bool {
        self.id.hasPrefix(Self.addedPrefix)
    }

    private static func builtIn(id: String, title: String, credit: String, file: String) -> Theme? {
        PackageResourceLookup.skinURL(named: file).map { Theme(id: id, title: title, credit: credit, skinURL: $0) }
    }
}
