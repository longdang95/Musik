struct AudioWaveform: Equatable, Sendable {
    static let count = 76

    private var head = SIMD64<Float>.zero
    private var tail = SIMD16<Float>.zero

    subscript(index: Int) -> Float {
        get {
            index < SIMD64<Float>.scalarCount ? self.head[index] : self.tail[index - SIMD64<Float>.scalarCount]
        }
        set {
            if index < SIMD64<Float>.scalarCount {
                self.head[index] = newValue
            } else {
                self.tail[index - SIMD64<Float>.scalarCount] = newValue
            }
        }
    }
}
