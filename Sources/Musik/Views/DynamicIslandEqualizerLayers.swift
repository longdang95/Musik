import QuartzCore

struct DynamicIslandEqualizerLayers {
    struct Timing {
        var duration = DynamicIslandEqualizerLevels.loopDuration
        var phase: CFTimeInterval = 0
        var mode = CAAnimationCalculationMode.linear
    }

    let bounds: CGRect
    let accent: CGColor
    let animated: Bool

    func make(_ skin: DynamicIslandEqualizerSkin) -> [CALayer] {
        switch skin {
        case .classicBars: self.bars(count: AudioSpectrumLevels.bandCount, width: 1.4, colors: [self.accent], mirrored: false)
        case .spectrum: self.bars(count: AudioSpectrumLevels.bandCount, width: 1.4, colors: DynamicIslandEqualizerPalette.spectrum, mirrored: false)
        case .mirror: self.bars(count: AudioSpectrumLevels.bandCount, width: 1.4, colors: [self.accent], mirrored: true)
        case .wave: [self.wave()]
        case .dots: self.dots()
        case .pulseRing: self.pulseRing()
        case .ledSegments: self.ledSegments()
        case .vuNeedle: self.vuNeedle()
        case .tubeGlow: self.tubeGlow()
        case .oscilloscope: self.oscilloscope()
        }
    }

    func levels(_ band: Int) -> [CGFloat] {
        DynamicIslandEqualizerLevels.keyframes(band: band).map { CGFloat($0) }
    }

    func run(_ layer: CALayer, _ keyPath: String, _ values: [some Any], _ timing: Timing = Timing()) {
        guard !values.isEmpty else { return }
        layer.setValue(values[values.count / 2], forKeyPath: keyPath)
        guard self.animated else { return }
        let animation = CAKeyframeAnimation(keyPath: keyPath)
        animation.values = values
        animation.duration = timing.duration
        animation.timeOffset = timing.phase
        animation.calculationMode = timing.mode
        animation.repeatCount = .infinity
        layer.add(animation, forKey: keyPath)
    }

    func shape(_ path: CGPath? = nil, stroke: CGColor? = nil, fill: CGColor? = nil, lineWidth: CGFloat = 1) -> CAShapeLayer {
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

    func trace(offset: (CGFloat) -> CGFloat) -> CGPath {
        let path = CGMutablePath()
        for step in 0 ... 32 {
            let x = self.bounds.minX + self.bounds.width * CGFloat(step) / 32
            let point = CGPoint(x: x, y: self.bounds.midY + offset(x - self.bounds.minX))
            if step == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        return path
    }

    func turn(_ frame: Int, cycles: CGFloat = 1) -> CGFloat {
        2 * .pi * cycles * CGFloat(frame) / CGFloat(DynamicIslandEqualizerLevels.frameCount)
    }

    private func bars(count: Int, width: CGFloat, colors: [CGColor], mirrored: Bool) -> [CALayer] {
        let spacing = (self.bounds.width - CGFloat(count) * width) / CGFloat(count - 1)
        return (0 ..< count).map { band in
            let bar = CALayer()
            bar.backgroundColor = colors[band % colors.count]
            bar.cornerRadius = width / 2
            bar.anchorPoint = CGPoint(x: 0.5, y: mirrored ? 0.5 : 1)
            bar.bounds.size.width = width
            bar.position = CGPoint(x: CGFloat(band) * (width + spacing) + width / 2, y: mirrored ? self.bounds.midY : self.bounds.maxY)
            self.run(bar, "bounds.size.height", self.levels(band).map { self.bounds.height * $0 })
            return bar
        }
    }

    private func wave() -> CALayer {
        let layer = self.shape(stroke: self.accent, lineWidth: 1.5)
        let cycles = 3 * CGFloat.pi / self.bounds.width
        let paths = self.levels(0).enumerated().map { frame, level in
            let amplitude = self.bounds.height * 0.42 * level
            let phase = self.turn(frame, cycles: 2)
            return self.trace { x in sin(x * cycles + phase) * amplitude }
        }
        self.run(layer, "path", paths)
        return layer
    }

    private func dots() -> [CALayer] {
        let diameter: CGFloat = 1.4
        let count = CGFloat(AudioSpectrumLevels.bandCount)
        let spacing = (self.bounds.width - count * diameter) / (count - 1)
        let travel = self.bounds.height - diameter
        return (0 ..< AudioSpectrumLevels.bandCount).map { band in
            let dot = CALayer()
            dot.backgroundColor = self.accent
            dot.cornerRadius = diameter / 2
            dot.bounds.size = CGSize(width: diameter, height: diameter)
            dot.position.x = CGFloat(band) * (diameter + spacing) + diameter / 2
            let floor = CGFloat(DynamicIslandEqualizerLevels.floor)
            self.run(dot, "position.y", self.levels(band).map { self.bounds.maxY - diameter / 2 - ($0 - floor) / (1 - floor) * travel })
            return dot
        }
    }

    private func pulseRing() -> [CALayer] {
        let radius = min(self.bounds.width, self.bounds.height) / 2 - 0.6
        let circle = CGPath(ellipseIn: CGRect(x: self.bounds.midX - radius, y: self.bounds.midY - radius, width: radius * 2, height: radius * 2), transform: nil)
        let rings = (0 ..< 2).map { ring in
            let layer = self.shape(circle, stroke: self.accent, lineWidth: 1.2)
            let timing = Timing(duration: 1.2, phase: Double(ring) * 0.6)
            self.run(layer, "transform.scale", [0.2, 0.6, 1.0], timing)
            self.run(layer, "opacity", [1.0, 0.6, 0.0], timing)
            return layer
        }
        let core = CALayer()
        core.backgroundColor = self.accent
        core.bounds.size = CGSize(width: 4.4, height: 4.4)
        core.cornerRadius = 2.2
        core.position = CGPoint(x: self.bounds.midX, y: self.bounds.midY)
        self.run(core, "transform.scale", self.levels(0).map { 0.55 + 0.45 * $0 })
        return rings + [core]
    }
}
