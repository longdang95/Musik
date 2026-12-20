import QuartzCore

final class DynamicIslandLiveEqualizerRenderer {
    let bounds: CGRect
    let accent: CGColor
    let skin: DynamicIslandEqualizerSkin
    private(set) var layers: [CALayer] = []

    private var bars: [CALayer] = []
    private var barWidth: CGFloat = 1.4
    private var barSpacing: CGFloat = 0
    private var mirroredBars = false
    private var dots: [CALayer] = []
    private var dotDiameter: CGFloat = 1.4
    private var ledCells: [CALayer] = []
    private var waveLayer: CAShapeLayer?
    private var oscilloscopeTrace: CAShapeLayer?
    private var needleLayer: CAShapeLayer?
    private var needlePivot = CGPoint.zero
    private var needleRadius: CGFloat = 0
    private var vuTicks: [CAShapeLayer] = []
    private var tubeLayer: CALayer?
    private var filaments: [CALayer] = []
    private var pulseCore: CALayer?
    private var pulseDots: [CALayer] = []
    private var pulseRadius: CGFloat = 0

    init(bounds: CGRect, accent: CGColor, skin: DynamicIslandEqualizerSkin) {
        self.bounds = bounds
        self.accent = accent
        self.skin = skin
        switch skin {
        case .classicBars: self.buildBars(width: 1.4, colors: [accent], mirrored: false)
        case .spectrum: self.buildBars(width: 1.4, colors: DynamicIslandEqualizerPalette.spectrum, mirrored: false)
        case .mirror: self.buildBars(width: 1.4, colors: [accent], mirrored: true)
        case .wave: self.buildWave()
        case .dots: self.buildDots()
        case .pulseRing: self.buildPulseRing()
        case .ledSegments: self.buildLEDSegments()
        case .vuNeedle: self.buildVUNeedle()
        case .tubeGlow: self.buildTubeGlow()
        case .oscilloscope: self.buildOscilloscope()
        }
    }

    func render(_ levels: AudioSpectrumLevels) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        switch self.skin {
        case .classicBars, .spectrum, .mirror:
            self.renderBars(levels)
        case .wave:
            self.waveLayer?.path = self.sampledPath(levels, cycles: 2, secondaryCycles: 1)
        case .dots:
            self.renderDots(levels)
        case .pulseRing:
            self.renderPulseRing(levels)
        case .ledSegments:
            self.renderLEDSegments(levels)
        case .vuNeedle:
            self.renderVUNeedle(levels)
        case .tubeGlow:
            self.renderTubeGlow(levels)
        case .oscilloscope:
            self.oscilloscopeTrace?.path = self.sampledPath(levels, cycles: 3, secondaryCycles: 1.3)
        }
        CATransaction.commit()
    }
}

extension DynamicIslandLiveEqualizerRenderer {
    private var levelFloor: CGFloat {
        CGFloat(AudioSpectrumLevels.minimum)
    }

    private func buildBars(width: CGFloat, colors: [CGColor], mirrored: Bool) {
        let count = CGFloat(AudioSpectrumLevels.bandCount)
        self.barWidth = width
        self.barSpacing = max(0, (self.bounds.width - count * width) / max(count - 1, 1))
        self.mirroredBars = mirrored
        self.bars = (0 ..< AudioSpectrumLevels.bandCount).map { index in
            let bar = CALayer()
            bar.backgroundColor = colors[index % colors.count]
            bar.cornerRadius = width / 2
            bar.anchorPoint = CGPoint(x: 0.5, y: mirrored ? 0.5 : 1)
            bar.bounds.size.width = width
            bar.position = CGPoint(x: self.barX(index), y: mirrored ? self.bounds.midY : self.bounds.maxY)
            return bar
        }
        self.layers = self.bars
    }

    private func renderBars(_ levels: AudioSpectrumLevels) {
        for (index, bar) in self.bars.enumerated() {
            let level = self.clamped(levels[index])
            let height = max(self.barWidth, self.bounds.height * level)
            bar.bounds.size = CGSize(width: self.barWidth, height: height)
            bar.position = CGPoint(x: self.barX(index), y: self.mirroredBars ? self.bounds.midY : self.bounds.maxY)
        }
    }

    private func barX(_ index: Int) -> CGFloat {
        self.barWidth / 2 + CGFloat(index) * (self.barWidth + self.barSpacing)
    }

    private func buildWave() {
        let layer = self.shape(stroke: self.accent, lineWidth: 1.5)
        self.waveLayer = layer
        self.layers = [layer]
    }

    private func buildDots() {
        let diameter: CGFloat = 1.4
        let spacing = (self.bounds.width - 7 * diameter) / 6
        self.dotDiameter = diameter
        self.dots = (0 ..< AudioSpectrumLevels.bandCount).map { band in
            let dot = CALayer()
            dot.backgroundColor = self.accent
            dot.cornerRadius = diameter / 2
            dot.bounds.size = CGSize(width: diameter, height: diameter)
            dot.position = CGPoint(x: diameter / 2 + CGFloat(band) * (diameter + spacing), y: self.bounds.midY)
            return dot
        }
        self.layers = self.dots
    }

    private func renderDots(_ levels: AudioSpectrumLevels) {
        let travel = self.bounds.height - self.dotDiameter
        for (band, dot) in self.dots.enumerated() {
            let normalized = (self.clamped(levels[band]) - self.levelFloor) / (1 - self.levelFloor)
            dot.position.y = self.bounds.maxY - self.dotDiameter / 2 - normalized * travel
        }
    }

    private func buildPulseRing() {
        let radius = min(self.bounds.width, self.bounds.height) / 2 - 0.6
        self.pulseRadius = radius
        let ring = self.shape(stroke: self.accent, lineWidth: 1)
        ring.path = CGPath(
            ellipseIn: CGRect(x: self.bounds.midX - radius, y: self.bounds.midY - radius, width: radius * 2, height: radius * 2),
            transform: nil
        )
        ring.opacity = 0.28
        let core = CALayer()
        core.backgroundColor = self.accent
        core.bounds.size = CGSize(width: 4.4, height: 4.4)
        core.cornerRadius = 2.2
        core.position = CGPoint(x: self.bounds.midX, y: self.bounds.midY)
        self.pulseCore = core
        self.pulseDots = (0 ..< AudioSpectrumLevels.bandCount).map { _ in
            let dot = CALayer()
            dot.backgroundColor = self.accent
            dot.bounds.size = CGSize(width: 1.2, height: 1.2)
            dot.cornerRadius = 0.6
            return dot
        }
        self.layers = [ring, core] + self.pulseDots
    }

    private func renderPulseRing(_ levels: AudioSpectrumLevels) {
        let values = (0 ..< AudioSpectrumLevels.bandCount).map { self.clamped(levels[$0]) }
        let average = values.reduce(0, +) / CGFloat(values.count)
        let scale = 0.55 + 0.45 * average
        self.pulseCore?.transform = CATransform3DMakeScale(scale, scale, 1)
        for (band, dot) in self.pulseDots.enumerated() {
            let level = values[band]
            let angle = -CGFloat.pi / 2 + CGFloat(band) * 2 * .pi / CGFloat(AudioSpectrumLevels.bandCount)
            let distance = 2.0 + level * max(0, self.pulseRadius - 2.2)
            dot.position = CGPoint(
                x: self.bounds.midX + cos(angle) * distance,
                y: self.bounds.midY + sin(angle) * distance
            )
            dot.opacity = Float(0.35 + 0.65 * level)
        }
    }

    private func buildLEDSegments() {
        let count = CGFloat(AudioSpectrumLevels.bandCount)
        let columnWidth: CGFloat = 1.4
        let spacing = (self.bounds.width - count * columnWidth) / (count - 1)
        let cellHeight = (self.bounds.height - 3) / 4
        self.ledCells = (0 ..< AudioSpectrumLevels.bandCount).flatMap { column in
            (0 ..< 4).map { segment in
                let cell = CALayer()
                cell.backgroundColor = segment == 3 ? DynamicIslandEqualizerPalette.red : segment == 2 ? DynamicIslandEqualizerPalette.amber : DynamicIslandEqualizerPalette.green
                cell.cornerRadius = 0.5
                cell.frame = CGRect(
                    x: CGFloat(column) * (columnWidth + spacing),
                    y: self.bounds.maxY - CGFloat(segment + 1) * (cellHeight + 1) + 1,
                    width: columnWidth,
                    height: cellHeight
                )
                return cell
            }
        }
        self.layers = self.ledCells
    }

    private func renderLEDSegments(_ levels: AudioSpectrumLevels) {
        for column in 0 ..< AudioSpectrumLevels.bandCount {
            let lit = Int((self.clamped(levels[column]) * 4).rounded())
            for segment in 0 ..< 4 {
                self.ledCells[column * 4 + segment].opacity = lit > segment ? 1 : 0.18
            }
        }
    }
}

extension DynamicIslandLiveEqualizerRenderer {
    private func buildVUNeedle() {
        let pivot = CGPoint(x: self.bounds.midX, y: self.bounds.maxY - 0.5)
        let radius = min(self.bounds.width / 2, self.bounds.height) - 0.8
        self.needlePivot = pivot
        self.needleRadius = radius
        let arc = CGMutablePath()
        arc.addLines(between: stride(from: 150, through: 55, by: -5).map { self.needlePoint(degrees: $0, distance: radius) })
        let redArc = CGMutablePath()
        redArc.addLines(between: stride(from: 55, through: 30, by: -5).map { self.needlePoint(degrees: $0, distance: radius) })
        self.needleLayer = self.shape(stroke: DynamicIslandEqualizerPalette.cream(), lineWidth: 1.1)
        self.vuTicks = (0 ..< AudioSpectrumLevels.bandCount).map { band in
            let angle = 150 - CGFloat(band) * 20
            let path = CGMutablePath()
            path.addLines(between: [
                self.needlePoint(degrees: angle, distance: radius - 2.2),
                self.needlePoint(degrees: angle, distance: radius),
            ])
            return self.shape(path: path, stroke: DynamicIslandEqualizerPalette.cream(), lineWidth: 0.7)
        }
        let hub = CGPath(
            ellipseIn: CGRect(x: pivot.x - 1.3, y: pivot.y - 1.3, width: 2.6, height: 2.6),
            transform: nil
        )
        self.layers = [
            self.shape(path: arc, stroke: DynamicIslandEqualizerPalette.cream(0.55)),
            self.shape(path: redArc, stroke: DynamicIslandEqualizerPalette.red),
        ] + self.vuTicks + [
            self.needleLayer ?? CALayer(),
            self.shape(path: hub, fill: DynamicIslandEqualizerPalette.cream()),
        ]
    }

    private func renderVUNeedle(_ levels: AudioSpectrumLevels) {
        let values = (0 ..< AudioSpectrumLevels.bandCount).map { self.clamped(levels[$0]) }
        let average = values.reduce(0, +) / CGFloat(values.count)
        let path = CGMutablePath()
        path.addLines(between: [self.needlePivot, self.needlePoint(degrees: 150 - average * 120, distance: self.needleRadius)])
        self.needleLayer?.path = path
        for (band, tick) in self.vuTicks.enumerated() {
            tick.opacity = Float(0.18 + 0.82 * values[band])
        }
    }

    private func needlePoint(degrees: CGFloat, distance: CGFloat) -> CGPoint {
        CGPoint(
            x: self.needlePivot.x + cos(degrees * .pi / 180) * distance,
            y: self.needlePivot.y - sin(degrees * .pi / 180) * distance
        )
    }

    private func buildTubeGlow() {
        let width = min(self.bounds.width - 2, 14)
        let tube = CALayer()
        tube.frame = CGRect(x: self.bounds.midX - width / 2, y: self.bounds.minY + 0.5, width: width, height: self.bounds.height - 1)
        tube.cornerRadius = width / 2
        tube.backgroundColor = DynamicIslandEqualizerPalette.ember()
        tube.shadowColor = DynamicIslandEqualizerPalette.ember()
        tube.shadowRadius = 2.5
        tube.shadowOffset = .zero
        tube.shadowOpacity = 0.8
        let filamentWidth: CGFloat = 0.9
        let spacing = (width - 3.2 - 7 * filamentWidth) / 6
        let originX = tube.frame.minX + 1.6 + filamentWidth / 2
        self.tubeLayer = tube
        self.filaments = (0 ..< AudioSpectrumLevels.bandCount).map { band in
            let filament = CALayer()
            filament.backgroundColor = DynamicIslandEqualizerPalette.cream()
            filament.cornerRadius = filamentWidth / 2
            filament.anchorPoint = CGPoint(x: 0.5, y: 1)
            filament.bounds.size.width = filamentWidth
            filament.position = CGPoint(x: originX + CGFloat(band) * (filamentWidth + spacing), y: tube.frame.maxY - 1.8)
            return filament
        }
        self.layers = [tube] + self.filaments
    }

    private func renderTubeGlow(_ levels: AudioSpectrumLevels) {
        let values = (0 ..< AudioSpectrumLevels.bandCount).map { self.clamped(levels[$0]) }
        let peak = values.max() ?? 0
        self.tubeLayer?.opacity = Float(0.25 + 0.55 * peak)
        let innerHeight = max(1, self.bounds.height - 5.3)
        for (band, filament) in self.filaments.enumerated() {
            let level = values[band]
            filament.bounds.size.height = max(0.8, innerHeight * level)
            filament.opacity = Float(0.35 + 0.65 * level)
        }
    }

    private func buildOscilloscope() {
        let grid = CGMutablePath()
        for fraction in [0.25, 0.75] {
            let y = self.bounds.minY + self.bounds.height * fraction
            grid.addLines(between: [CGPoint(x: self.bounds.minX, y: y), CGPoint(x: self.bounds.maxX, y: y)])
        }
        let trace = self.shape(stroke: DynamicIslandEqualizerPalette.phosphor(), lineWidth: 1.2)
        trace.shadowColor = DynamicIslandEqualizerPalette.phosphor()
        trace.shadowRadius = 1.5
        trace.shadowOffset = .zero
        trace.shadowOpacity = 0.8
        self.oscilloscopeTrace = trace
        self.layers = [
            self.shape(path: grid, stroke: DynamicIslandEqualizerPalette.phosphor(0.18), lineWidth: 0.5),
            trace,
        ]
    }

    private func sampledPath(_ levels: AudioSpectrumLevels, cycles: CGFloat, secondaryCycles: CGFloat) -> CGPath {
        let path = CGMutablePath()
        let steps = 36
        for step in 0 ... steps {
            let fraction = CGFloat(step) / CGFloat(steps)
            let band = min(AudioSpectrumLevels.bandCount - 1, Int(fraction * CGFloat(AudioSpectrumLevels.bandCount)))
            let level = self.clamped(levels[band])
            let amplitude = self.bounds.height * 0.42 * level
            let value = sin(fraction * 2 * .pi * cycles) * 0.65 + sin(fraction * 2 * .pi * secondaryCycles) * 0.35
            let point = CGPoint(x: self.bounds.minX + self.bounds.width * fraction, y: self.bounds.midY + value * amplitude)
            if step == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        return path
    }

    private func shape(path: CGPath? = nil, stroke: CGColor? = nil, fill: CGColor? = nil, lineWidth: CGFloat = 1) -> CAShapeLayer {
        let layer = CAShapeLayer()
        layer.frame = self.bounds
        layer.path = path
        layer.strokeColor = stroke
        layer.fillColor = fill
        layer.lineWidth = lineWidth
        layer.lineCap = .round
        layer.lineJoin = .round
        return layer
    }

    private func clamped(_ value: Float) -> CGFloat {
        CGFloat(min(max(value, 0), 1))
    }
}
