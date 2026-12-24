/// Rondas de trabajo y descanso, con un descanso largo al final. Las mismas reglas que en Windows.
///
/// Ninguna fase empieza sola: espera a que el usuario esté listo.
struct Pomodoro: Equatable {
    typealias Instant = ContinuousClock.Instant

    enum Phase: CaseIterable {
        case focus, shortBreak, longBreak

        var minutes: Int {
            switch self {
            case .focus: 25
            case .shortBreak: 5
            case .longBreak: 15
            }
        }
    }

    static let rounds = 4

    private(set) var phase = Phase.focus
    /// De 1 a `rounds`.
    private(set) var round = 1
    private(set) var countdown = Countdown()

    /// Hay una fase corriendo o en pausa.
    var isActive: Bool { countdown.state != .idle }
    var isRunning: Bool { countdown.end != nil }
    /// A mitad de las rondas, esperando a empezar la siguiente fase.
    var isWaiting: Bool { !isActive && self != Pomodoro() }

    mutating func start(at now: Instant) { countdown.start(for: .seconds(phase.minutes * 60), at: now) }
    mutating func pause(at now: Instant) { countdown.pause(at: now) }
    mutating func resume(at now: Instant) { countdown.resume(at: now) }

    /// La fase se ha acabado. Prepara la siguiente.
    mutating func finish() {
        countdown.cancel()
        switch phase {
        case .focus:
            phase = round == Self.rounds ? .longBreak : .shortBreak
        case .shortBreak:
            (phase, round) = (.focus, round + 1)
        case .longBreak:
            (phase, round) = (.focus, 1)
        }
    }

    /// Pasa a la siguiente fase sin esperar, y sigue si estaba corriendo.
    mutating func skip(at now: Instant) {
        let wasRunning = isRunning
        finish()
        if wasRunning { start(at: now) }
    }

    /// Vuelve al principio.
    mutating func cancel() { self = Pomodoro() }
}
