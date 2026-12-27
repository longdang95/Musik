import Compression
import Foundation
import zlib

struct SkinArchive {
    private struct Entry {
        let path: [String]
        let isEncrypted: Bool
        let method: Int
        let checksum: Int
        let packedSize: Int
        let size: Int
        let headerOffset: Int
    }

    private let files: [String: Data]

    init(contentsOf url: URL) throws {
        try self.init(data: Data(contentsOf: url))
    }

    init(data: Data) throws {
        let bytes = Bytes(data)
        let entries = try Self.entries(in: bytes)
        let root = try Self.root(of: entries)
        var files: [String: Data] = [:]
        for entry in entries where entry.path.dropLast() == root {
            if let name = entry.path.last, files[name] == nil {
                files[name] = try Self.unpack(entry, in: bytes)
            }
        }
        self.files = files
    }

    func file(named name: String) -> Data? {
        self.files[name]
    }

    private static func root(of entries: [Entry]) throws -> ArraySlice<String> {
        let paths = entries.map(\.path).filter { $0.count <= 2 }
        let folders = paths.filter { $0.last == "main.bmp" }.map { $0.dropLast() }
        guard let root = folders.min(by: { $0.count < $1.count }) else { throw SkinError.missingMainWindow }
        return root
    }

    private static func unpack(_ entry: Entry, in bytes: Bytes) throws -> Data {
        let header = entry.headerOffset
        guard !entry.isEncrypted, try bytes.uint32(header) == 0x0403_4B50 else { throw SkinError.unreadableArchive }
        let start = try header + 30 + bytes.uint16(header + 26) + bytes.uint16(header + 28)
        let packed = try Data(bytes.slice(start, entry.packedSize))
        let contents = switch entry.method {
        case 0: packed
        case 8: try self.inflate(packed, size: entry.size)
        default: throw SkinError.unreadableArchive
        }
        guard contents.count == entry.size, self.checksum(contents) == entry.checksum else { throw SkinError.unreadableArchive }
        return contents
    }

    private static func inflate(_ packed: Data, size: Int) throws -> Data {
        var unread = packed[...]
        var output = Data()
        do {
            let filter = try InputFilter(.decompress, using: .zlib) { (length: Int) -> Data? in
                defer { unread = unread.dropFirst(length) }
                return unread.isEmpty ? nil : unread.prefix(length)
            }
            while let part = try filter.readData(ofLength: 65536), !part.isEmpty, output.count <= size {
                output += part
            }
        } catch {
            throw SkinError.unreadableArchive
        }
        return output
    }

    private static func checksum(_ data: Data) -> Int {
        data.withUnsafeBytes { buffer in
            Int(crc32(0, buffer.bindMemory(to: UInt8.self).baseAddress, UInt32(buffer.count)))
        }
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
                checksum: bytes.uint32(offset + 16),
                packedSize: bytes.uint32(offset + 20),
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
