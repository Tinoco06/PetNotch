/// Un cronómetro. Como la cuenta atrás, recibe el instante y no usa relojes.
struct Stopwatch: Equatable {
    typealias Instant = ContinuousClock.Instant

    enum State: Equatable {
        case idle
        case running(since: Instant)
        case paused(at: Duration)
    }

    private(set) var state = State.idle

    var reading: ClockReading {
        switch state {
        case .idle: .still(.zero)
        case .running(let start): .since(start)
        case .paused(let elapsed): .still(elapsed)
        }
    }

    var isPaused: Bool { if case .paused = state { true } else { false } }

    mutating func start(at now: Instant) { state = .running(since: now) }

    mutating func pause(at now: Instant) {
        if case .running(let start) = state { state = .paused(at: now - start) }
    }

    mutating func resume(at now: Instant) {
        if case .paused(let elapsed) = state { state = .running(since: now - elapsed) }
    }

    mutating func cancel() { state = .idle }
}
