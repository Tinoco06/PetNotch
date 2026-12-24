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

/// Cómo se escribe lo que falta y cuándo cambia el texto.
///
/// Cada cambio de dibujo gasta, así que lo que está siempre a la vista va en minutos hasta el último.
nonisolated struct CountdownFormat {
    /// Con segundos desde el principio. Para lo que se mira un momento.
    var isPrecise: Bool

    /// Absorbe el error de restar fechas: al llegar justo a 24:00 no debe leerse 24:01.
    private static let slack = 0.01

    /// "25 min", "0:59", "24:13" o "1:05:00".
    func text(_ left: TimeInterval) -> String {
        let seconds = Self.wholeSeconds(left)
        guard isPrecise || seconds <= 60 else { return "\((seconds + 59) / 60) min" }
        let tail = String(format: "%02d", seconds % 60)
        guard seconds >= 3600 else { return "\(seconds / 60):\(tail)" }
        return "\(seconds / 3600):\(String(format: "%02d", seconds / 60 % 60)):\(tail)"
    }

    /// Cuánto faltará cuando el texto cambie. `nil` si ya ha terminado.
    func nextChange(after left: TimeInterval) -> TimeInterval? {
        let seconds = Self.wholeSeconds(left)
        guard seconds > 0 else { return nil }
        guard isPrecise || seconds <= 60 else { return TimeInterval(((seconds + 59) / 60 - 1) * 60) }
        return TimeInterval(seconds - 1)
    }

    /// Hacia arriba: mientras quede algo, no pone cero.
    private static func wholeSeconds(_ left: TimeInterval) -> Int { max(0, Int((left - slack).rounded(.up))) }
}
