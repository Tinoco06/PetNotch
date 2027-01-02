/// Estado de la isla: qué fase se ve y cuándo cambia.
///
/// Es el único sitio donde se decide. Recibe eventos con su instante y no usa relojes ni
/// temporizadores: quien la usa llama con `.tick` al llegar `deadline`. En reposo `deadline`
/// es `nil`, así que la app no despierta.
public struct IslandState: Sendable {
    public typealias Instant = ContinuousClock.Instant

    public enum Phase: Sendable, Equatable, CaseIterable {
        /// Apagada, a pantalla completa o con la pantalla apagada.
        case hidden
        /// Oculta tras el notch. Si no lo hay, es la isla quien lo dibuja.
        case idle
        /// Una actividad, en las alas.
        case compact
        /// Un resumen, al dejar el cursor encima.
        case peek
        /// El panel completo, tras un clic.
        case expanded

        /// La abrió el usuario, no una actividad.
        public var isOpen: Bool { self == .peek || self == .expanded }
    }

    public enum Event: Sendable, Equatable {
        /// Hay dónde ponerla y la ventana se puede ver.
        case available(Bool)
        case pointer(inside: Bool)
        case click
        /// Abrir y cerrar sin cursor. Lo usan VoiceOver y los atajos de teclado. Sigue abierta hasta
        /// que se cierra así, o hasta que el cursor entra y sale.
        case open
        case dismiss
        /// El usuario está escribiendo en la isla: que el cursor se vaya no la cierra. Al terminar,
        /// si el cursor está fuera, sí.
        case hold(Bool)
        case post(Activity)
        case end(Activity.ID)
        case endAll(module: String)
        /// Modo concentración: con `true`, solo se enseña lo importante.
        case focusMode(Bool)
        /// Ha llegado `deadline`.
        case tick
    }

    public struct Timing: Sendable, Equatable {
        /// Cuánto debe quedarse el cursor para abrir el vistazo. Evita abrirlo al pasar.
        public var peekDelay: Duration
        /// Cuánto se espera al salir el cursor. Perdona un roce fuera del borde.
        public var closeDelay: Duration

        public init(peekDelay: Duration = .milliseconds(250), closeDelay: Duration = .milliseconds(300)) {
            self.peekDelay = peekDelay
            self.closeDelay = closeDelay
        }
    }

    public private(set) var phase: Phase = .hidden
    /// La actividad que toca enseñar. Con la isla abierta no cambia el panel: aparece dentro.
    public var activity: Activity? { arbiter.current }

    private let timing: Timing
    private var arbiter = ActivityArbiter()
    private var isAvailable = false
    private var isPointerInside = false
    private var isHeld = false
    /// Cuándo se abre el vistazo o se cierra lo que esté abierto.
    private var pointerDeadline: Instant?

    public init(timing: Timing = Timing()) {
        self.timing = timing
    }

    /// Cuándo hay que enviar `.tick`. `nil` si no hay nada pendiente.
    public var deadline: Instant? {
        [pointerDeadline, arbiter.nextExpiry].compactMap(\.self).min()
    }

    public mutating func handle(_ event: Event, at now: Instant) {
        switch event {
        case .available(let available):
            isAvailable = available
            if !available {
                isPointerInside = false
                isHeld = false
                pointerDeadline = nil
            }
            // Antes de mirar qué ha caducado: lo que esperaba a ser visto empieza a contar ahora.
            arbiter.setSeen(available, at: now)
        case .pointer(let inside):
            pointerMoved(inside: inside, at: now)
        case .click:
            guard isAvailable else { break }
            // Un clic demuestra que el cursor está dentro, aunque su aviso no haya llegado.
            isPointerInside = true
            pointerDeadline = nil
            phase = .expanded
        case .open:
            guard isAvailable else { break }
            isPointerInside = false
            pointerDeadline = nil
            phase = .expanded
        case .dismiss:
            pointerDeadline = nil
            isHeld = false
            if phase.isOpen { phase = .idle }
        case .hold(let held):
            guard held != isHeld, phase.isOpen else { break }
            isHeld = held
            pointerDeadline = held || isPointerInside ? nil : now + timing.closeDelay
        case .post(let activity):
            arbiter.post(activity, at: now)
        case .end(let id):
            arbiter.end(id)
        case .endAll(let module):
            arbiter.endAll(from: module)
        case .focusMode(let isOn):
            arbiter.hidesTransient = isOn
        case .tick:
            break
        }
        settle(at: now)
    }

    private mutating func pointerMoved(inside: Bool, at now: Instant) {
        guard isAvailable, inside != isPointerInside else { return }
        isPointerInside = inside
        // Dentro se abre lo cerrado y fuera se cierra lo abierto. Lo demás anula lo pendiente.
        pointerDeadline = inside == phase.isOpen || isHeld ? nil : now + (inside ? timing.peekDelay : timing.closeDelay)
    }

    /// Aplica lo que haya vencido y deja la fase que corresponde.
    private mutating func settle(at now: Instant) {
        arbiter.expire(at: now)
        guard isAvailable else {
            phase = .hidden
            return
        }
        if let pointerDeadline, pointerDeadline <= now {
            self.pointerDeadline = nil
            phase = isPointerInside ? .peek : .idle
        }
        if !phase.isOpen {
            phase = arbiter.current == nil ? .idle : .compact
        }
    }
}
