import SwiftUI

struct EqualizerSkinPanel: View {
    let skin: EqualizerSkin
    let style: EqualizerSkinStyle
    let gains: [Float]
    let setGain: (Int, Float) -> Void

    var body: some View {
        HStack(spacing: 0) {
            self.cheek
            VStack(alignment: .leading, spacing: 6) {
                Text(self.skin.displayName.uppercased())
                    .font(.system(size: 9, weight: .semibold, design: self.style.panel.fontDesign))
                    .tracking(2)
                    .foregroundStyle(self.style.panel.label.opacity(0.7))
                self.bandRow { index, _ in Text(Self.format(self.gain(at: index))) }
                ZStack {
                    self.grid
                    if self.style.display.meter == .curve {
                        self.curve
                    }
                    self.bandRow { index, band in
                        EqualizerSkinFader(style: self.style, gain: self.gain(at: index), bandLabel: "\(band.displayLabel) \(String(localized: "Hz"))") {
                            self.setGain(index, $0)
                        }
                    }
                }
                self.bandRow { _, band in Text(band.displayLabel).fontWeight(.semibold) }
            }
            .font(.system(size: 10, design: self.style.panel.fontDesign).monospacedDigit())
            .foregroundStyle(self.style.panel.label)
            .padding(12)
            self.cheek
        }
        .background(LinearGradient(colors: self.style.panel.faceplate, startPoint: .top, endPoint: .bottom))
        .clipShape(.rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(self.style.panel.bezel, lineWidth: 1.5))
    }

    private var capInset: CGFloat {
        self.style.fader.capSize.height / 2
    }

    @ViewBuilder
    private var cheek: some View {
        if let wood = self.style.panel.cheeks {
            LinearGradient(colors: [wood.opacity(0.85), wood, wood.opacity(0.7)], startPoint: .leading, endPoint: .trailing)
                .frame(width: 16)
        }
    }

    @ViewBuilder
    private var grid: some View {
        if let color = self.style.display.grid {
            VStack(spacing: 0) {
                ForEach(0 ..< 5, id: \.self) { index in
                    if index > 0 { Spacer(minLength: 0) }
                    Rectangle().fill(color).frame(height: 1)
                }
            }
            .padding(.vertical, self.capInset)
        }
    }

    private var curve: some View {
        EQCurveShape(gains: self.gains, verticalInset: self.capInset, span: 1)
            .stroke(self.style.display.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            .shadow(color: self.style.display.accent.opacity(self.style.display.glow > 0 ? 0.8 : 0), radius: self.style.display.glow)
            .allowsHitTesting(false)
            .drawingGroup()
    }

    private func bandRow(@ViewBuilder _ content: @escaping (Int, EQBand) -> some View) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(EQBand.defaultBands.enumerated()), id: \.element.id) { index, band in
                content(index, band).frame(maxWidth: .infinity)
            }
        }
    }

    private func gain(at index: Int) -> Float {
        self.gains[safe: index] ?? 0
    }

    private static func format(_ gain: Float) -> String {
        "\(gain > 0 ? "+" : "")\(String(format: "%.1f", gain))"
    }
}
