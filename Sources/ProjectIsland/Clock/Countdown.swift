import Foundation

/// Una cuenta atrás. No usa relojes: recibe el instante, y quien la usa la termina al llegar `end`.
struct Countdown: Equatable {
    typealias Instant = ContinuousClock.Instant

    enum State: Equatable {
        case idle
        case running(until: Instant)
        case paused(left: Duration)
    }

    /// Más no cabría en el ala, y ya no es una cuenta atrás corta.
    static let longest: Duration = .seconds(180 * 60)

    private(set) var state = State.idle

    /// Cuándo termina. `nil` si no está corriendo.
    var end: Instant? {
        if case .running(let end) = state { end } else { nil }
    }

    func left(at now: Instant) -> Duration {
        switch state {
        case .idle: .zero
        case .running(let end): max(.zero, end - now)
        case .paused(let left): left
        }
    }

    var reading: ClockReading {
        switch state {
        case .idle: .still(.zero)
        case .running(let end): .until(end)
        case .paused(let left): .still(left)
        }
    }

    var isPaused: Bool { if case .paused = state { true } else { false } }

    mutating func start(for duration: Duration, at now: Instant) {
        state = .running(until: now + min(duration, Self.longest))
    }

    /// Alarga la que hay, corriendo o en pausa.
    mutating func add(_ duration: Duration, at now: Instant) {
        let left = min(left(at: now) + duration, Self.longest)
        switch state {
        case .idle: break
        case .running: state = .running(until: now + left)
        case .paused: state = .paused(left: left)
        }
    }

    mutating func pause(at now: Instant) {
        if case .running = state { state = .paused(left: left(at: now)) }
    }

    mutating func resume(at now: Instant) {
        if case .paused(let left) = state { state = .running(until: now + left) }
    }

    mutating func cancel() { state = .idle }
}
