import CoreGraphics

struct WinampButtonFaces {
    private struct State {
        let isOn: Bool
        var isPressed = false
        var isEnabled = true

        static let all = [
            State(isOn: false), State(isOn: false, isPressed: true), State(isOn: true), State(isOn: true, isPressed: true),
            State(isOn: false, isEnabled: false), State(isOn: true, isEnabled: false),
        ]
    }

    private struct Label {
        let color: SkinColor
        let columns: ClosedRange<Int>
        let rows: ClosedRange<Int>
    }

    private struct Lamp {
        let off: SkinBitmap
        let on: SkinBitmap
    }

    private static let surroundingLight = [0x30, 0x74, 0x90]
    private static let fringeLight = 0x74
    private static let labelLight = 0x74
    private static let lampColumn = 3
    private static let lowerLabel = (columns: 2 ... 18, rows: 5 ... 12)

    private let skin: WinampSkin
    private let lamp: Lamp?
    private let onColor: SkinColor?

    init(_ skin: WinampSkin) {
        self.skin = skin
        self.lamp = Self.lamp(in: skin)
        self.onColor = Self.upperCap(.equalizer, State(isOn: true), in: skin).flatMap(Self.label)?.color
    }

    var sheet: CGImage? {
        let cell = WinampSprite.faceCell
        var sheet = SkinBitmap(width: cell.width * State.all.count, height: cell.height * WinampButton.allCases.count)
        for button in WinampButton.allCases {
            for (column, state) in State.all.enumerated() {
                guard let face = self.face(button, state) else { continue }
                sheet.draw(face, at: SkinPoint(x: column * cell.width, y: button.rawValue * cell.height))
            }
        }
        return sheet.image
    }

    private func face(_ button: WinampButton, _ state: State) -> SkinBitmap? {
        switch button {
        case .lyrics: self.upperFace(button, from: .equalizer, state)
        case .mainWindow: self.upperFace(button, from: .playlist, state)
        case .like, .airPlay, .mute, .more: self.lowerFace(button, state)
        }
    }
}

extension WinampButtonFaces {
    private func upperFace(_ button: WinampButton, from sprite: WinampSprite, _ state: State) -> SkinBitmap? {
        guard var face = Self.upperCap(sprite, state, in: self.skin), let label = Self.label(of: face) else { return nil }
        for y in label.rows {
            face.fill(label.columns.map { SkinPoint(x: $0, y: y) }, minimum: 0)
        }
        Self.surroundings(of: face).forEach { face[$0] = nil }
        let icon = SkinBitmap(button.icon, color: label.color)
        let left = (label.columns.lowerBound + label.columns.upperBound + 1 - icon.width) / 2
        face.draw(icon, at: SkinPoint(x: left, y: label.rows.lowerBound))
        if !state.isEnabled {
            face.fade()
        }
        return face
    }

    private static func surroundings(of cap: SkinBitmap) -> Set<SkinPoint> {
        let outside = self.surroundingLight.lazy
            .map { light in cap.region(from: cap.border) { $0.luminance >= light } }
            .first { !$0.contains(SkinPoint(x: 11, y: 6)) } ?? []
        let fringe = outside.flatMap(\.neighbors).filter { cap[$0].map { $0.luminance >= self.fringeLight } ?? false }
        return outside.union(fringe)
    }

    private static func upperCap(_ sprite: WinampSprite, _ state: State, in skin: WinampSkin) -> SkinBitmap? {
        let sprite = sprite.movingSource(x: state.isPressed ? 46 : 0, y: state.isOn ? 12 : 0)
        guard let image = skin.image(sprite), CGSize(width: image.width, height: image.height) == sprite.source.size else { return nil }
        let frame = CGRect(origin: sprite.position, size: CGSize(width: image.width, height: image.height + 1))
        return skin.draw([.window, sprite], in: frame).flatMap(SkinBitmap.init)
    }

    private static func label(of cap: SkinBitmap) -> Label? {
        guard let color = cap.darkest(columns: 10 ... 13, rows: 6 ... 7) else { return nil }
        let edge = cap.region(from: cap.border) { $0 == color }
        let ink = cap.points.filter { (3 ... 20).contains($0.x) && (3 ... 11).contains($0.y) && cap[$0] == color && !edge.contains($0) }
        guard let columns = ink.map(\.x).range, let rows = ink.map(\.y).range else { return nil }
        return Label(color: color, columns: columns, rows: rows)
    }

    private static func lamp(in skin: WinampSkin) -> Lamp? {
        let images = [0, 12].compactMap { skin.image(.equalizer.movingSource(y: $0)).flatMap(SkinBitmap.init) }
        guard images.count == 2 else { return nil }
        let changed = images[0].points.filter {
            (3 ... 18).contains($0.x) && (3 ... 9).contains($0.y) && images[0][$0] != images[1][$0]
        }
        guard let columns = changed.map(\.x).range, let rows = changed.map(\.y).range, columns.count <= 4 else { return nil }
        let lamps = images.map {
            $0.cropped(columns: columns.lowerBound - 1 ... columns.upperBound + 1, rows: rows.lowerBound - 1 ... rows.upperBound + 1)
        }
        return Lamp(off: lamps[0], on: lamps[1])
    }
}

extension WinampButtonFaces {
    private func lowerFace(_ button: WinampButton, _ state: State) -> SkinBitmap? {
        guard let labelled = self.lowerCap(button), let color = labelled.darkest(columns: 4 ... 15, rows: 6 ... 11) else { return nil }
        var face = self.blankLowerCap(labelled)
        let body = face.lightRegion(from: [SkinPoint(x: 9, y: 9)])
        guard let columns = body.filter({ $0.y == 9 }).map(\.x).range, let rows = body.filter({ $0.x == 9 }).map(\.y).range else { return nil }
        let background = Self.surroundings(of: face)
        let lamp = button.hasLamp ? self.lamp : nil
        let isTinted = state.isOn && lamp == nil
        let icon = SkinBitmap(button.icon, color: isTinted ? self.onColor ?? color : color)
        let shift = state.isPressed ? 1 : 0
        let middle = (rows.lowerBound + rows.upperBound + 1) / 2 + shift
        let left = lamp.map { Self.lampColumn + $0.off.width + 1 } ?? (columns.lowerBound + columns.upperBound + 1 - icon.width) / 2
        if state.isPressed {
            face.press(body, toward: color)
        }
        face.draw(icon, at: SkinPoint(x: left + shift, y: middle - icon.height / 2))
        if let lamp {
            face.draw(state.isOn ? lamp.on : lamp.off, at: SkinPoint(x: Self.lampColumn + shift, y: middle - lamp.off.height / 2))
        }
        if !state.isEnabled {
            face.fade(except: background)
        }
        return face
    }

    private func blankLowerCap(_ cap: SkinBitmap) -> SkinBitmap {
        var cap = cap
        let others = WinampButton.lower.compactMap(self.lowerCap)
        for x in Self.lowerLabel.columns {
            for y in Self.lowerLabel.rows.lowerBound ... Self.lowerLabel.rows.upperBound + 1 {
                cap[SkinPoint(x: x, y: y)] = others.compactMap { $0[SkinPoint(x: x, y: y)] }.max { $0.luminance < $1.luminance }
            }
            cap.fill(Self.lowerLabel.rows.map { SkinPoint(x: x, y: $0) }, minimum: Self.labelLight)
        }
        return cap
    }

    private func lowerCap(_ button: WinampButton) -> SkinBitmap? {
        let frame = button.frame
        let source = CGRect(x: frame.minX, y: frame.minY - CGFloat(WinampSprite.playlistBottom) + 72, width: frame.width, height: frame.height)
        guard let image = self.skin.sheet(.playlist)?.cropping(to: source), CGSize(width: image.width, height: image.height) == source.size
        else { return nil }
        return SkinBitmap(image)
    }
}

private extension [Int] {
    var range: ClosedRange<Int>? {
        self.min().flatMap { low in self.max().map { low ... $0 } }
    }
}
