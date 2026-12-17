import SwiftUI

struct EqualizerSkinFader: View {
    let style: EqualizerSkinStyle
    let gain: Float
    let bandLabel: String
    let setGain: (Float) -> Void

    @Environment(\.isEnabled) private var isEnabled

    private static let segmentCount = 24

    var body: some View {
        GeometryReader { geometry in
            let capHeight = self.style.fader.capSize.height
            let travel = max(geometry.size.height - capHeight, 0)
            ZStack(alignment: .top) {
                self.track.frame(maxWidth: .infinity, maxHeight: .infinity)
                self.cap.position(x: geometry.size.width / 2, y: capHeight / 2 + (1 - EqualizerFaderScale.fraction(for: self.gain)) * travel)
            }
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                guard self.isEnabled else { return }
                self.setGain(EqualizerFaderScale.gain(atY: value.location.y - capHeight / 2, height: travel))
            })
        }
        .accessibilityElement()
        .accessibilityLabel(self.bandLabel)
        .accessibilityValue("\(self.gain > 0 ? "+" : "")\(String(format: "%.1f", self.gain)) dB")
        .accessibilityAdjustableAction { direction in
            guard self.isEnabled else { return }
            let step = direction == .increment ? EqualizerFaderScale.step : -EqualizerFaderScale.step
            self.setGain(EqualizerFaderScale.clamp(self.gain + step))
        }
    }

    @ViewBuilder
    private var track: some View {
        switch self.style.display.meter {
        case .curve:
            Capsule().fill(self.style.fader.track).frame(width: 4)
        case .segments:
            VStack(spacing: 2) {
                ForEach(0 ..< Self.segmentCount, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(self.isLit(index) ? self.style.display.accent : self.style.display.unlit)
                        .shadow(color: self.isLit(index) ? self.style.display.accent.opacity(0.7) : .clear, radius: self.style.display.glow / 2)
                }
            }
            .frame(width: 10)
        }
    }

    private var cap: some View {
        let gradient = LinearGradient(colors: self.style.fader.cap, startPoint: .top, endPoint: .bottom)
        return ZStack {
            switch self.style.fader.capShape {
            case .pill:
                Capsule().fill(gradient)
                Capsule().fill(self.style.fader.capMark).frame(height: 2).padding(.horizontal, 5)
            case .block:
                RoundedRectangle(cornerRadius: 2).fill(gradient)
                Rectangle().fill(self.style.fader.capMark).frame(height: 2)
            case .knob:
                Circle().fill(gradient)
                Capsule().fill(self.style.fader.capMark).frame(width: 2, height: 8).offset(y: -4)
            }
        }
        .frame(width: self.style.fader.capSize.width, height: self.style.fader.capSize.height)
        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
    }

    private func isLit(_ index: Int) -> Bool {
        let level = EQSettings.maxGainDB - (Float(index) + 0.5) * (EQSettings.maxGainDB - EQSettings.minGainDB) / Float(Self.segmentCount)
        return self.gain > 0 ? (level > 0 && level <= self.gain) : (level < 0 && level >= self.gain)
    }
}
