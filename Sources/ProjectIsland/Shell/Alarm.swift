/// Un único aviso pendiente: poner otro sustituye al anterior.
///
/// Es la única forma en que la app se despierta sola. Sin nada pendiente no gasta nada.
final class Alarm {
    private let action: () -> Void
    private var task: Task<Void, Never>?

    init(action: @escaping () -> Void) { self.action = action }

    deinit { task?.cancel() }

    /// - Parameter tolerance: cuánto puede retrasarlo macOS para juntarlo con otros.
    func set(_ instant: ContinuousClock.Instant?, tolerance: Duration = .milliseconds(20)) {
        task?.cancel()
        task = instant.map { instant in
            Task { [weak self] in
                try? await Task.sleep(until: instant, tolerance: tolerance, clock: .continuous)
                guard !Task.isCancelled else { return }
                self?.action()
            }
        }
    }
}
