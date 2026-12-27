@MainActor
final class StartupRun<State: Equatable> {
    private var finished: State?

    func run(for state: State, _ work: () async -> Bool) async {
        guard self.finished != state else { return }
        self.finished = nil
        if await work(), !Task.isCancelled {
            self.finished = state
        }
    }
}
