import Compression
import Foundation

enum SkinError: Error {
    case unreadableArchive
    case missingMainWindow
}

struct SkinArchive {
    private struct Entry {
        let path: [String]
        let isEncrypted: Bool
        let method: Int
        let compressedSize: Int
        let size: Int
        let headerOffset: Int
    }

    private let bytes: Bytes
    private let entries: [String: Entry]

    init(data: Data) throws {
        self.bytes = Bytes(data)
        let entries = try Self.entries(in: self.bytes)
        let folders = entries.filter { $0.path.count <= 2 && $0.path.last == "main.bmp" }.map { $0.path.dropLast() }
        guard let root = folders.min(by: { $0.count < $1.count }) else { throw SkinError.missingMainWindow }
        let files = entries.filter { $0.path.dropLast() == root }.compactMap { entry in entry.path.last.map { ($0, entry) } }
        self.entries = Dictionary(files) { first, _ in first }
    }

    func file(named name: String) -> Data? {
        self.entries[name].flatMap { try? self.contents(of: $0) }
    }

    private func contents(of entry: Entry) throws -> Data {
        guard !entry.isEncrypted, try self.bytes.uint32(entry.headerOffset) == 0x0403_4B50 else { throw SkinError.unreadableArchive }
        let start = try entry.headerOffset + 30 + self.bytes.uint16(entry.headerOffset + 26) + self.bytes.uint16(entry.headerOffset + 28)
        let packed = try self.bytes.slice(start, entry.compressedSize)
        switch entry.method {
        case 0 where entry.size == entry.compressedSize: return Data(packed)
        case 8: return try Self.inflate(Array(packed), size: entry.size)
        default: throw SkinError.unreadableArchive
        }
    }

    private static func inflate(_ packed: [UInt8], size: Int) throws -> Data {
        guard size > 0 else { return Data() }
        var output = Data(count: size)
        let written = output.withUnsafeMutableBytes { buffer in
            buffer.bindMemory(to: UInt8.self).baseAddress.map {
                compression_decode_buffer($0, size, packed, packed.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard written == size else { throw SkinError.unreadableArchive }
        return output
    }

    private static func entries(in bytes: Bytes) throws -> [Entry] {
        let end = try self.endOfDirectory(in: bytes)
        var offset = try bytes.uint32(end + 16)
        return try (0 ..< bytes.uint16(end + 10)).map { _ in
            guard try bytes.uint32(offset) == 0x0201_4B50 else { throw SkinError.unreadableArchive }
            let nameLength = try bytes.uint16(offset + 28)
            let name = try bytes.slice(offset + 46, nameLength)
            let path = (String(bytes: name, encoding: .utf8) ?? String(bytes: name, encoding: .isoLatin1) ?? "").lowercased()
                .split(omittingEmptySubsequences: false) { $0 == "/" || $0 == "\\" }
                .map(String.init)
            let entry = try Entry(
                path: path,
                isEncrypted: bytes.uint16(offset + 8) & 1 == 1,
                method: bytes.uint16(offset + 10),
                compressedSize: bytes.uint32(offset + 20),
                size: bytes.uint32(offset + 24),
                headerOffset: bytes.uint32(offset + 42)
            )
            offset += try 46 + nameLength + bytes.uint16(offset + 30) + bytes.uint16(offset + 32)
            return entry
        }
    }

    private static func endOfDirectory(in bytes: Bytes) throws -> Int {
        let last = bytes.count - 22
        guard last >= 0 else { throw SkinError.unreadableArchive }
        let candidates = (max(0, last - 0xFFFF) ... last).reversed()
        guard let end = try candidates.first(where: { try bytes.uint32($0) == 0x0605_4B50 }) else { throw SkinError.unreadableArchive }
        return end
    }
}

private struct Bytes {
    private let storage: [UInt8]

    init(_ data: Data) {
        self.storage = Array(data)
    }

    var count: Int {
        self.storage.count
    }

    func slice(_ offset: Int, _ length: Int) throws -> ArraySlice<UInt8> {
        guard offset >= 0, length >= 0, offset <= self.count, length <= self.count - offset else { throw SkinError.unreadableArchive }
        return self.storage[offset ..< offset + length]
    }

    func uint16(_ offset: Int) throws -> Int {
        try self.integer(offset, 2)
    }

    func uint32(_ offset: Int) throws -> Int {
        try self.integer(offset, 4)
    }

    private func integer(_ offset: Int, _ length: Int) throws -> Int {
        try self.slice(offset, length).reversed().reduce(0) { $0 << 8 | Int($1) }
    }
}
