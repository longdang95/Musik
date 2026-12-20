import QuartzCore

enum DynamicIslandEqualizerPalette {
    static var spectrum: [CGColor] {
        [red, amber, yellow, green, sky, blue, violet]
    }

    static var red: CGColor {
        CGColor(red: 0.94, green: 0.27, blue: 0.27, alpha: 1)
    }

    static var amber: CGColor {
        CGColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1)
    }

    static var yellow: CGColor {
        CGColor(red: 0.98, green: 0.84, blue: 0.16, alpha: 1)
    }

    static var green: CGColor {
        CGColor(red: 0.13, green: 0.77, blue: 0.37, alpha: 1)
    }

    static var sky: CGColor {
        CGColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 1)
    }

    static var blue: CGColor {
        CGColor(red: 0.24, green: 0.49, blue: 0.98, alpha: 1)
    }

    static var violet: CGColor {
        CGColor(red: 0.64, green: 0.36, blue: 0.95, alpha: 1)
    }

    static func cream(_ alpha: CGFloat = 1) -> CGColor {
        CGColor(red: 0.96, green: 0.90, blue: 0.78, alpha: alpha)
    }

    static func ember(_ alpha: CGFloat = 1) -> CGColor {
        CGColor(red: 0.98, green: 0.57, blue: 0.24, alpha: alpha)
    }

    static func phosphor(_ alpha: CGFloat = 1) -> CGColor {
        CGColor(red: 0.29, green: 0.87, blue: 0.50, alpha: alpha)
    }
}

extension DynamicIslandEqualizerLayers {
    func ledSegments() -> [CALayer] {
        let count = CGFloat(AudioSpectrumLevels.bandCount)
        let columnWidth: CGFloat = 1.4
        let spacing = (self.bounds.width - count * columnWidth) / (count - 1)
        let cellHeight = (self.bounds.height - 3) / 4
        return (0 ..< AudioSpectrumLevels.bandCount).flatMap { column in
            (0 ..< 4).map { segment in
                let cell = CALayer()
                cell.backgroundColor = segment == 3 ? DynamicIslandEqualizerPalette.red : segment == 2 ? DynamicIslandEqualizerPalette.amber : DynamicIslandEqualizerPalette.green
                cell.cornerRadius = 0.6
                cell.frame = CGRect(x: CGFloat(column) * (columnWidth + spacing), y: self.bounds.maxY - CGFloat(segment + 1) * (cellHeight + 1) + 1, width: columnWidth, height: cellHeight)
                let lit = self.levels(column).map { Int(($0 * 4).rounded()) > segment ? 1.0 : 0.18 }
                self.run(cell, "opacity", lit, Timing(mode: .discrete))
                return cell
            }
        }
    }

    func vuNeedle() -> [CALayer] {
        let pivot = CGPoint(x: self.bounds.midX, y: self.bounds.maxY - 0.5)
        let radius = min(self.bounds.width / 2, self.bounds.height) - 0.8
        let point = { (degrees: CGFloat, distance: CGFloat) in
            CGPoint(x: pivot.x + cos(degrees * .pi / 180) * distance, y: pivot.y - sin(degrees * .pi / 180) * distance)
        }
        let arc = { (from: CGFloat, to: CGFloat) -> CGPath in
            let path = CGMutablePath()
            path.addLines(between: stride(from: from, through: to, by: -5).map { point($0, radius) })
            return path
        }
        let needle = self.shape(stroke: DynamicIslandEqualizerPalette.cream(), lineWidth: 1.1)
        let needles = self.levels(0).map { level -> CGPath in
            let path = CGMutablePath()
            path.addLines(between: [pivot, point(150 - level * 120, radius)])
            return path
        }
        self.run(needle, "path", needles)
        let hub = CGPath(ellipseIn: CGRect(x: pivot.x - 1.3, y: pivot.y - 1.3, width: 2.6, height: 2.6), transform: nil)
        return [
            self.shape(arc(150, 55), stroke: DynamicIslandEqualizerPalette.cream(0.55)),
            self.shape(arc(55, 30), stroke: DynamicIslandEqualizerPalette.red),
            needle,
            self.shape(hub, fill: DynamicIslandEqualizerPalette.cream()),
        ]
    }

    func tubeGlow() -> [CALayer] {
        let tube = CALayer()
        tube.frame = CGRect(x: self.bounds.midX - 3.5, y: self.bounds.minY + 0.5, width: 7, height: self.bounds.height - 1)
        tube.cornerRadius = 3.5
        tube.backgroundColor = DynamicIslandEqualizerPalette.ember()
        tube.shadowColor = DynamicIslandEqualizerPalette.ember()
        tube.shadowRadius = 2.5
        tube.shadowOffset = .zero
        tube.shadowOpacity = 0.8
        self.run(tube, "opacity", self.levels(0).map { 0.3 + 0.6 * $0 })
        let filament = CALayer()
        filament.frame = CGRect(x: self.bounds.midX - 0.6, y: tube.frame.minY + 2.5, width: 1.2, height: tube.frame.height - 5)
        filament.cornerRadius = 0.6
        filament.backgroundColor = DynamicIslandEqualizerPalette.cream()
        self.run(filament, "opacity", self.levels(0).map { 0.5 + 0.5 * $0 })
        return [tube, filament]
    }

    func oscilloscope() -> [CALayer] {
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
        let paths = self.levels(2).enumerated().map { frame, level in
            let amplitude = self.bounds.height * 0.4 * level
            let (fast, slow) = (self.turn(frame, cycles: 3), self.turn(frame))
            return self.trace { x in
                let carrier: CGFloat = sin(x * 1.3 + fast) * 0.6
                let drift: CGFloat = sin(x * 0.45 - slow) * 0.4
                return (carrier + drift) * amplitude
            }
        }
        self.run(trace, "path", paths)
        return [self.shape(grid, stroke: DynamicIslandEqualizerPalette.phosphor(0.18), lineWidth: 0.5), trace]
    }
}
