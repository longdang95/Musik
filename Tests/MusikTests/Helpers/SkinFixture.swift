import CoreGraphics
import Foundation
import Testing
@testable import Musik

enum SkinFixture {
    struct Member {
        let name: String
        let contents: Data
        var packed: Data?
        var size: Int?
        var checksum: Int?
        var flags = 0
    }

    static func write(_ files: [(name: String, contents: Data)]) throws -> URL {
        try self.write(self.archive(files))
    }

    static func write(_ archive: Data) throws -> URL {
        let url = URL.temporaryDirectory.appending(path: "musik-\(UUID().uuidString).wsz")
        try archive.write(to: url)
        return url
    }

    static func bitmap(width: Int, height: Int, color: SkinColor) -> Data {
        self.bitmap(width: width, height: height) { _, _ in color }
    }

    static func bitmap(width: Int, height: Int, color: (_ x: Int, _ y: Int) -> SkinColor) -> Data {
        let padding = [UInt8](repeating: 0, count: (4 - width * 3 % 4) % 4)
        let pixels = Data((0 ..< height).reversed().flatMap { y in
            (0 ..< width).map { color($0, y) }.flatMap { [$0.blue, $0.green, $0.red] } + padding
        })
        return Data("BM".utf8) + self.uint32(54 + pixels.count, 0, 54, 40, width, height)
            + self.uint16(1, 24) + self.uint32(0, pixels.count, 0, 0, 0, 0) + pixels
    }

    static func color(in image: CGImage?, x: Int, y: Int) throws -> SkinColor {
        let pixel = try #require(image?.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)))
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        var bytes = [UInt8](repeating: 0, count: 4)
        try bytes.withUnsafeMutableBytes { buffer in
            let context = try #require(CGContext(
                data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ))
            context.draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        return SkinColor(red: bytes[0], green: bytes[1], blue: bytes[2])
    }

    static func colors(in image: CGImage?) throws -> [SkinColor] {
        let image = try #require(image)
        return try (0 ..< image.height).flatMap { y in try (0 ..< image.width).map { try self.color(in: image, x: $0, y: y) } }
    }

    static func archive(_ files: [(name: String, contents: Data)]) -> Data {
        self.archive(files.map { Member(name: $0.name, contents: $0.contents) })
    }

    static func archive(_ members: [Member]) -> Data {
        var body = Data()
        var directory = Data()
        for member in members {
            let name = Data(member.name.utf8)
            let stored = member.packed ?? member.contents
            let checksum = member.checksum ?? self.checksum(member.contents)
            let details = self.uint16(member.flags, member.packed == nil ? 0 : 8, 0, 0)
                + self.uint32(checksum, stored.count, member.size ?? member.contents.count) + self.uint16(name.count, 0)
            let offset = body.count
            body += Data("PK\u{3}\u{4}".utf8) + self.uint16(20) + details + name + stored
            directory += Data("PK\u{1}\u{2}".utf8) + self.uint16(20, 20) + details
                + self.uint16(0, 0, 0) + self.uint32(0, offset) + name
        }
        return body + directory + Data("PK\u{5}\u{6}".utf8) + self.uint16(0, 0, members.count, members.count)
            + self.uint32(directory.count, body.count) + self.uint16(0)
    }

    private static func checksum(_ data: Data) -> Int {
        let remainder = data.reduce(UInt32.max) { partial, byte in
            (0 ..< 8).reduce(partial ^ UInt32(byte)) { value, _ in value & 1 == 1 ? value >> 1 ^ 0xEDB8_8320 : value >> 1 }
        }
        return Int(~remainder)
    }

    private static func uint16(_ values: Int...) -> Data {
        Data(values.flatMap { [UInt8($0 & 0xFF), UInt8($0 >> 8 & 0xFF)] })
    }

    private static func uint32(_ values: Int...) -> Data {
        values.reduce(Data()) { $0 + self.uint16($1 & 0xFFFF, $1 >> 16) }
    }
}
