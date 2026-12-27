import CoreGraphics

struct SkinBitmap: Equatable {
    private static let keyLight = 0x60
    private static let pressedShade = 0.4
    private static let disabledFade = 0.5

    let width: Int
    let height: Int
    private var pixels: [SkinColor?]

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        self.pixels = Array(repeating: nil, count: width * height)
    }

    init?(_ image: CGImage) {
        self.init(width: image.width, height: image.height)
        let size = CGSize(width: image.width, height: image.height)
        guard let context = CGContext.skinCanvas(size: size) else { return nil }
        context.draw(image, in: CGRect(origin: .zero, size: size))
        guard let data = context.data else { return nil }
        for index in self.pixels.indices {
            let offset = index / self.width * context.bytesPerRow + index % self.width * 4
            let bytes = (0 ..< 3).map { data.load(fromByteOffset: offset + $0, as: UInt8.self) }
            self.pixels[index] = SkinColor(red: bytes[0], green: bytes[1], blue: bytes[2])
        }
    }

    init(_ rows: [String], color: SkinColor) {
        self.init(width: rows.first?.count ?? 0, height: rows.count)
        self.pixels = rows.joined().map { $0 == "#" ? color : nil }
    }

    subscript(point: SkinPoint) -> SkinColor? {
        get {
            self.contains(point) ? self.pixels[point.y * self.width + point.x] : nil
        }
        set {
            guard self.contains(point) else { return }
            self.pixels[point.y * self.width + point.x] = newValue
        }
    }

    var points: [SkinPoint] {
        self.pixels.indices.map { SkinPoint(x: $0 % self.width, y: $0 / self.width) }
    }

    var border: [SkinPoint] {
        self.points.filter { $0.x == 0 || $0.y == 0 || $0.x == self.width - 1 || $0.y == self.height - 1 }
    }

    var image: CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let context = CGContext(
            data: nil, width: self.width, height: self.height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        for point in self.points {
            guard let color = self[point] else { continue }
            context.setFillColor(color.cgColor)
            context.fill(CGRect(x: point.x, y: self.height - 1 - point.y, width: 1, height: 1))
        }
        return context.makeImage()
    }

    func region(from seeds: [SkinPoint], where matches: (SkinColor) -> Bool) -> Set<SkinPoint> {
        var region: Set<SkinPoint> = []
        var pending = seeds
        while let point = pending.popLast() {
            guard let color = self[point], matches(color), region.insert(point).inserted else { continue }
            pending += point.neighbors
        }
        return region
    }

    func lightRegion(from seeds: [SkinPoint]) -> Set<SkinPoint> {
        self.region(from: seeds) { $0.luminance >= Self.keyLight }
    }

    func darkRegion(from seeds: [SkinPoint]) -> Set<SkinPoint> {
        self.region(from: seeds) { $0.luminance < Self.keyLight }
    }

    mutating func press(_ region: Set<SkinPoint>, toward dark: SkinColor) {
        for point in region {
            self[point] = self[point]?.mixed(with: dark, by: Self.pressedShade)
        }
    }

    mutating func fade(except background: Set<SkinPoint> = []) {
        guard let average = SkinColor(averageOf: self.pixels.compactMap(\.self)) else { return }
        for point in self.points where !background.contains(point) {
            self[point] = self[point]?.mixed(with: average, by: Self.disabledFade)
        }
    }

    func darkest(columns: ClosedRange<Int>, rows: ClosedRange<Int>) -> SkinColor? {
        rows.flatMap { y in columns.compactMap { self[SkinPoint(x: $0, y: y)] } }.min { $0.luminance < $1.luminance }
    }

    func cropped(columns: ClosedRange<Int>, rows: ClosedRange<Int>) -> SkinBitmap {
        var result = SkinBitmap(width: columns.count, height: rows.count)
        for point in result.points {
            result[point] = self[SkinPoint(x: point.x + columns.lowerBound, y: point.y + rows.lowerBound)]
        }
        return result
    }

    mutating func draw(_ other: SkinBitmap, at corner: SkinPoint) {
        for point in other.points {
            guard let color = other[point] else { continue }
            self[SkinPoint(x: corner.x + point.x, y: corner.y + point.y)] = color
        }
    }

    mutating func fill(_ line: [SkinPoint], minimum: Int) {
        guard line.count > 1, let first = line.first, let last = line.last else { return }
        let step = (x: line[1].x - first.x, y: line[1].y - first.y)
        guard let before = self[SkinPoint(x: first.x - step.x, y: first.y - step.y)],
              let after = self[SkinPoint(x: last.x + step.x, y: last.y + step.y)],
              min(before.luminance, after.luminance) >= minimum
        else { return }
        for (index, point) in line.enumerated() {
            let blank = before.mixed(with: after, by: Double(index + 1) / Double(line.count + 1))
            guard let color = self[point], color.luminance < blank.luminance else { continue }
            self[point] = blank
        }
    }

    private func contains(_ point: SkinPoint) -> Bool {
        (0 ..< self.width).contains(point.x) && (0 ..< self.height).contains(point.y)
    }
}

struct SkinPoint: Hashable {
    let x: Int
    let y: Int

    var neighbors: [SkinPoint] {
        [(-1, 0), (1, 0), (0, -1), (0, 1)].map { SkinPoint(x: self.x + $0.0, y: self.y + $0.1) }
    }
}

extension SkinColor {
    init?(averageOf colors: [SkinColor]) {
        guard !colors.isEmpty else { return nil }
        func average(_ channel: KeyPath<SkinColor, UInt8>) -> UInt8 {
            UInt8(colors.reduce(0) { $0 + Int($1[keyPath: channel]) } / colors.count)
        }
        self.init(red: average(\.red), green: average(\.green), blue: average(\.blue))
    }

    var luminance: Int {
        (Int(self.red) * 21 + Int(self.green) * 72 + Int(self.blue) * 7) / 100
    }

    func mixed(with other: SkinColor, by fraction: Double) -> SkinColor {
        func mix(_ from: UInt8, _ to: UInt8) -> UInt8 {
            UInt8((Double(from) + (Double(to) - Double(from)) * min(max(fraction, 0), 1)).rounded())
        }
        return SkinColor(red: mix(self.red, other.red), green: mix(self.green, other.green), blue: mix(self.blue, other.blue))
    }
}
