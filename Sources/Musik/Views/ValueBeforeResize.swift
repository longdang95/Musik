final class ValueBeforeResize<Value> {
    private(set) var latest: Value
    private var previous: Value
    private var metrics: TextMetrics?

    init(_ value: Value) {
        self.latest = value
        self.previous = value
    }

    func update(at metrics: TextMetrics, _ change: (inout Value) -> Void) {
        if self.metrics != metrics {
            self.previous = self.latest
            self.metrics = metrics
        }
        change(&self.latest)
    }

    func value(before metrics: TextMetrics) -> Value {
        self.metrics == metrics ? self.previous : self.latest
    }
}
