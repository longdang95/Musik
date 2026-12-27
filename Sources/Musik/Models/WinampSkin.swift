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
        case main, titleBar, transport, position, volume, balance, shuffleRepeat, playState, digits, text, playlist, frame, controls
        case faces, pressedCorner, disabledCorner, disabledControls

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
            case .frame: ["gen.bmp"]
            case .controls: ["genex.bmp"]
            case .faces, .pressedCorner, .disabledCorner, .disabledControls: []
            }
        }
    }

    static let playerSize = CGSize(width: 275, height: 116)

    let playlistColors: PlaylistColors
    let visualizerColors: [SkinColor]
    let windowColors: WinampWindowColors
    let font: WinampSkinFont?
    let titleFont: WinampTitleFont?
    private(set) var preview: CGImage?
    private var sheets: [Sheet: CGImage]

    init(archive: SkinArchive, fallback: WinampSkin?) throws {
        var sheets = fallback?.sheets ?? [:]
        sheets[.main] = nil
        for sheet in Sheet.allCases {
            let images = sheet.fileNames.compactMap(archive.file(named:)).compactMap(Self.decode)
            sheets[sheet] = images.first ?? sheets[sheet]
        }
        sheets[.frame] = sheets[.frame].flatMap(WinampTitleFont.joinSplitRows(of:))
        guard sheets[.main] != nil else { throw SkinError.missingMainWindow }
        self.sheets = sheets
        self.font = sheets[.text].flatMap(WinampSkinFont.init)
        self.titleFont = sheets[.frame].flatMap(WinampTitleFont.init)
        self.playlistColors = PlaylistColors(file: archive.file(named: "pledit.txt"))
        self.visualizerColors = Self.visualizerColors(file: archive.file(named: "viscolor.txt"))
        self.windowColors = WinampWindowColors(
            controls: sheets[.controls], frame: sheets[.frame], titleFont: self.titleFont, currentText: self.playlistColors.currentText
        )
        self.sheets[.faces] = WinampButtonFaces(self).sheet
        let corner = WinampCornerFaces(self)
        self.sheets[.pressedCorner] = corner.pressed
        self.sheets[.disabledCorner] = corner.disabled
        self.sheets[.disabledControls] = self.disabledControls
        self.preview = self.draw(WinampSprite.idlePlayer, in: CGRect(origin: .zero, size: Self.playerSize))
    }

    func sheet(_ sheet: Sheet) -> CGImage? {
        self.sheets[sheet]
    }

    func image(_ sprite: WinampSprite) -> CGImage? {
        self.sheets[sprite.sheet]?.cropping(to: sprite.source)
    }

    private static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }
        let size = CGSize(width: image.width, height: image.height)
        return CGContext.skinCanvas(size: size).flatMap { context in
            context.draw(image, in: CGRect(origin: .zero, size: size))
            return context.makeImage()
        }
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
