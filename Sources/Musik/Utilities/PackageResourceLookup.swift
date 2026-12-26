import AppKit
import SwiftUI

enum PackageResourceLookup {
    static let localizationBundle: Bundle? = {
        let roots = [Bundle.main, Bundle(for: WebKitManager.self)] + Bundle.allBundles + Bundle.allFrameworks
        let directories = roots.flatMap { bundle -> [URL?] in [bundle.resourceURL, bundle.bundleURL, bundle.bundleURL.deletingLastPathComponent(), bundle.executableURL?.deletingLastPathComponent()] }
        return directories.lazy.compactMap { $0.flatMap { Bundle(url: $0.appending(path: "Musik_Musik.bundle")) } }.first
    }()

    static func skinURL(named name: String) -> URL? {
        self.localizationBundle?.url(forResource: name, withExtension: "wsz", subdirectory: "Skins")
    }

    static let brandAccentNSColor = NSColor(named: "AccentColor", bundle: .main)
        ?? localizationBundle.flatMap { NSColor(named: "AccentColor", bundle: $0) }
        ?? NSColor(srgbRed: 1.0, green: 0.0, blue: 0.337, alpha: 1.0)

    static let brandAccent = Color(nsColor: Self.brandAccentNSColor)
}
