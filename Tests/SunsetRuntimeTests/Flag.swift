import AemiKernel

/// A flag set from a task.
final class Flag: Sendable {
    private let state = Lock(false)

    var value: Bool {
        state.withLock { $0 }
    }

    func set() {
        state.withLock { $0 = true }
    }
}
