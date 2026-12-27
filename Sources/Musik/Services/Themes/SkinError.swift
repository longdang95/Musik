import Foundation

enum SkinError: LocalizedError {
    case unreadableArchive
    case missingMainWindow
    case fileTooLarge
    case contentsTooLarge
    case unsafeContents
    case imageTooLarge
    case modernSkin

    var errorDescription: String? {
        switch self {
        case .unreadableArchive: String(localized: "This file is damaged or isn't a Winamp skin.")
        case .missingMainWindow: String(localized: "This file has no usable main window image, so it can't be used as a classic Winamp skin.")
        case .fileTooLarge: String(localized: "This file is larger than 20 MB.")
        case .contentsTooLarge: String(localized: "This skin is larger than 64 MB when unpacked.")
        case .unsafeContents: String(localized: "This file contains links, other archives or unsafe file paths.")
        case .imageTooLarge: String(localized: "This skin contains an image that is too large.")
        case .modernSkin: String(localized: "This is a modern Winamp skin. Musicc only supports classic skins (.wsz).")
        }
    }
}
