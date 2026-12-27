import CoreGraphics
import Foundation
import ImageIO

struct SkinColor: Hashable {
    let red: UInt8
    let green: UInt8
    let blue: UInt8
}

extension SkinColor {
    init(_ hex: UInt32) {
        self.init(red: UInt8(hex >> 16 & 0xFF), green: UInt8(hex >> 8 & 0xFF), blue: UInt8(hex & 0xFF))
    }

    init?(hex: String) {
        guard hex.count == 6, let value = UInt32(hex, radix: 16) else { return nil }
        self.init(value)
    }
}

struct WinampSkin {
    enum Sheet: CaseIterable {
        case main, titleBar, transport, position, volume, balance, shuffleRepeat, playState, digits, text, playlist, faces, pressedCorner

        fileprivate var fileNames: [String] {
            switch self {
            case .main: ["main.bmp"]
            case .titleBar: ["titlebar.bmp"]
            case .transport: ["cbuttons.bmp"]
            case .position: ["posbar.bmp"]
            case .volume: ["volume.bmp"]
            case .balance: ["balance.bmp", "volume.bmp"]
            case .shuffleRepeat: ["shufrep.bmp"]
            case .playState: ["playpaus.bmp"]
            case .digits: ["nums_ex.bmp", "numbers.bmp"]
            case .text: ["text.bmp"]
            case .playlist: ["pledit.bmp"]
            case .faces, .pressedCorner: []
            }
        }
    }

    static let playerSize = CGSize(width: 275, height: 116)
    private static let maximumImageSide = 1024

    let playlistColors: PlaylistColors
    let visualizerColors: [SkinColor]
    let font: WinampSkinFont?
    private(set) var preview: CGImage?
    private var sheets: [Sheet: CGImage]

    init(archive: SkinArchive, fallback: WinampSkin?) throws {
        var sheets = fallback?.sheets ?? [:]
        sheets[.main] = nil
        for sheet in Sheet.allCases {
            let images = try sheet.fileNames.compactMap(archive.file(named:)).compactMap(Self.decode)
            sheets[sheet] = images.first ?? sheets[sheet]
        }
        guard sheets[.main] != nil else { throw SkinError.missingMainWindow }
        self.sheets = sheets
        self.font = sheets[.text].flatMap(WinampSkinFont.init)
        self.playlistColors = PlaylistColors(file: archive.file(named: "pledit.txt"))
        self.visualizerColors = Self.visualizerColors(file: archive.file(named: "viscolor.txt"))
        self.sheets[.faces] = WinampButtonFaces(self).sheet
        self.sheets[.pressedCorner] = WinampPressedCorner.sheet(for: self)
        self.preview = self.draw(WinampSprite.idlePlayer, in: CGRect(origin: .zero, size: Self.playerSize))
    }

    func sheet(_ sheet: Sheet) -> CGImage? {
        self.sheets[sheet]
    }

    func image(_ sprite: WinampSprite) -> CGImage? {
        self.sheets[sprite.sheet]?.cropping(to: sprite.source)
    }

    private static func decode(_ data: Data) throws -> CGImage? {
        guard let declared = self.bitmapSize(data) else { return nil }
        guard max(declared.width, declared.height) <= self.maximumImageSide else { throw SkinError.imageTooLarge }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              max(image.width, image.height) <= self.maximumImageSide
        else { return nil }
        let size = CGSize(width: image.width, height: image.height)
        return CGContext.skinCanvas(size: size).flatMap { context in
            context.draw(image, in: CGRect(origin: .zero, size: size))
            return context.makeImage()
        }
    }

    private static func bitmapSize(_ data: Data) -> (width: Int, height: Int)? {
        let header = Array(data.prefix(26))
        guard header.count == 26, header.starts(with: Array("BM".utf8)) else { return nil }
        let isCoreHeader = header[14 ..< 18].elementsEqual([12, 0, 0, 0])
        let length = isCoreHeader ? 2 : 4
        let sides = [18, 18 + length].map { offset in
            header[offset ..< offset + length].reversed().reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        }
        let height = isCoreHeader ? Int(sides[1]) : Int(Int32(bitPattern: sides[1]).magnitude)
        return (Int(sides[0]), height)
    }
}

extension CGContext {
    static func skinCanvas(size: CGSize) -> CGContext? {
        CGColorSpace(name: CGColorSpace.sRGB).flatMap { space in
            CGContext(
                data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            )
        }
    }
}
