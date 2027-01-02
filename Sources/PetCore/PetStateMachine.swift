/// Decide qué hace la mascota y cuándo cambia.
///
/// Es el único sitio donde se decide. Recibe eventos con su instante y con el lugar donde se ve
/// la mascota, y devuelve lo que hay que dibujar. No usa relojes: quien la usa llama con
/// `.tick` al llegar `deadline`.
///
/// Los plazos salen de aquí y no de avisos de fin de animación. Así ninguna animación anterior
/// puede avisar tarde y cambiar el estado equivocado.
public struct PetStateMachine: Sendable {
    public typealias Instant = ContinuousClock.Instant

    public enum Event: Sendable, Equatable {
        /// Se puede ver. `false` a pantalla completa, con la sesión bloqueada o la pantalla apagada.
        case visible(Bool)
        case zoneChanged(PetZone)
        /// El usuario abre o cierra la isla. Abierta, la mascota se esconde tras el notch.
        case islandOpen(Bool)
        case click, doubleClick
        /// El cursor se mueve un rato encima.
        case caress
        /// El cursor se mueve cerca. `offset`: píxeles de arte desde el centro de la mascota.
        case pointerMoved(offset: Int)
        /// Empieza una canción, o se para la música.
        case musicPlaying(Bool)
        /// El usuario está a lo suyo un rato: en cuanto se queda quieta se duerme, hasta que acabe.
        case quietTime(Bool)
        /// Ha terminado algo que esperaba el usuario: se despierta y juega, o sale si estaba escondida.
        case celebrate
        case grabbed, released
        case activityChanged(PetActivity)
        /// `false` con Reducir movimiento: poses fijas y sin paseos.
        case canMove(Bool)
        /// Ha llegado `deadline`.
        case tick
    }

    public struct Timing: Sendable, Equatable {
        public var idle: ClosedRange<Double> = 4...12
        public var play: ClosedRange<Double> = 3...6
        /// Lo que baila al empezar una canción. Toda ella serían horas de dibujar sin parar.
        public var dance: ClosedRange<Double> = 6...10
        public var sleep: ClosedRange<Double> = 120...300
        /// Lo que descansa escondida tras el notch entre una salida y otra.
        public var home: ClosedRange<Double> = 20...60
        /// Lo que tarda en salir o despertar si su hora llegó cuando no se la veía.
        public var comeback: Duration = .seconds(2)
        /// Se duerme tras este rato sin que nadie le haga caso.
        public var sleepAfter: Duration = .seconds(45)
        /// Para que varios clics seguidos no reinicien el sobresalto.
        public var reactCooldown: Duration = .milliseconds(800)
        /// Cuánto hay que mover el cursor cerca para que quiera jugar, y cada cuánto como mucho.
        public var playfulAfter: Duration = .milliseconds(1500)
        public var playfulCooldown: Duration = .seconds(60)
        /// Un hueco mayor que este entre movimientos del cursor empieza la cuenta otra vez.
        public var pointerGap: Duration = .milliseconds(700)
        /// Cuánto más rápido va con prisa, si no tiene clip propio.
        public var runFactor: Double = 2.5

        public init() {}
    }

    /// Lo que se está dibujando.
    public private(set) var action = PetAction(state: .hidden, facing: .right)
    /// Cuándo hay que enviar `.tick`. `nil` si no espera nada.
    public private(set) var deadline: Instant?

    public var state: PetState { action.state }

    private let manifest: PetManifest
    private let personality: PetPersonality
    private let timing: Timing
    private var random: SeededGenerator

    private var zone: PetZone
    private var activity: PetActivity
    private var isVisible = false
    private var isIslandOpen = false
    private var isMusicPlaying = false
    private var isQuietTime = false
    /// Tiene algo que celebrar en cuanto llegue adonde se la vea.
    private var isCelebrating = false
    /// Ídem, con una canción que acaba de empezar.
    private var wantsToDance = false
    private var canMove = true
    /// Qué estaba haciendo al dejar de verse, si era descansar, y hasta cuándo. Al volver sigue
    /// igual, y el tiempo ha seguido contando: si empezara de cero, quien cambia mucho de
    /// escritorio no la vería salir nunca.
    private var resting: (state: PetState, until: Instant)?

    /// Lo último sorteado, para no repetirse.
    private var history: [PetState] = []
    /// Desde cuándo nadie le hace caso.
    private var ignoredSince: Instant?
    private var reactAllowedAt: Instant?
    private var playfulAllowedAt: Instant?
    private var pointer: (first: Instant, last: Instant)?

    public init(
        manifest: PetManifest,
        zone: PetZone,
        personality: PetPersonality = .standard,
        activity: PetActivity = .normal,
        timing: Timing = Timing(),
        seed: UInt64
    ) {
        self.manifest = manifest
        self.zone = zone
        self.personality = personality
        self.activity = activity
        self.timing = timing
        random = SeededGenerator(seed: seed)
    }

    /// - Parameter x: dónde se ve ahora la mascota, también a mitad de un paseo.
    /// - Returns: lo que hay que dibujar, o `nil` si no cambia nada.
    public mutating func handle(_ event: Event, at now: Instant, x: Int) -> PetAction? {
        let old = action
        var restarted = false

        switch event {
        case .visible(let visible):
            guard visible != isVisible else { break }
            isVisible = visible
            if !visible { resting = deadline.flatMap { state == .sleep || isAtHome ? (state, $0) : nil } }
            restarted = placeOrHide(at: now, x: x)
        case .islandOpen(let open):
            guard open != isIslandOpen else { break }
            isIslandOpen = open
            // Dormida no molesta: se queda donde está, y la isla la tapa.
            if state != .sleep || !open { restarted = placeOrHide(at: now, x: x) }
        case .zoneChanged(let zone):
            guard zone != self.zone else { break }
            self.zone = zone
            restarted = adaptToZone(at: now, x: x)
        case .canMove(let canMove):
            guard canMove != self.canMove else { break }
            self.canMove = canMove
            // Lo que estuviera haciendo se dibuja de otra forma.
            if state != .hidden { rest(at: now, x: x); restarted = true }
        case .activityChanged(let activity):
            self.activity = activity
        case .click, .caress:
            guard canInterrupt(with: .react) else { break }
            notice(at: now)
            guard now >= reactAllowedAt ?? now else { break }
            reactAllowedAt = now + timing.reactCooldown
            begin(.react, until: now + clipDuration(.react))
            restarted = true
        case .doubleClick:
            // El primer clic la ha sobresaltado: es la única vez que algo menor la interrumpe.
            guard canInterrupt(with: .play) || state == .react else { break }
            notice(at: now)
            startPlaying(at: now)
            restarted = true
        case .pointerMoved(let offset):
            pointerMoved(offset: offset, at: now)
        case .musicPlaying(let playing):
            isMusicPlaying = playing
            // Si está con algo más importante, bailará al acabar.
            wantsToDance = playing && manifest[.dance] != nil && !isQuietTime && !isIslandOpen && (state != .hidden || isAtHome)
            if wantsToDance, canInterrupt(with: .dance) || state == .dance || isAtHome {
                notice(at: now)
                rest(at: now, x: x)
                restarted = true
            } else if !playing, state == .dance {
                rest(at: now, x: x)
            }
        case .quietTime(let quiet):
            guard quiet != isQuietTime else { break }
            isQuietTime = quiet
            if quiet { wantsToDance = false }
            // Sin cambiar el dibujo: solo cuánto le queda de sueño.
            if state == .sleep { deadline = quiet ? nil : now + timing.comeback }
        case .celebrate:
            guard isVisible, !isIslandOpen, state.priority < PetState.dragged.priority, state != .hidden || isAtHome else { break }
            notice(at: now)
            isCelebrating = true
            rest(at: now, x: x)
            restarted = true
        case .grabbed:
            guard state != .hidden, manifest[.dragged] != nil else { break }
            notice(at: now)
            begin(.dragged, until: nil)
        case .released:
            guard state == .dragged else { break }
            rest(at: now, x: x)
        case .tick:
            guard let deadline, deadline <= now else { break }
            restarted = finish(at: now, x: x)
        }
        return restarted || action != old ? action : nil
    }

    // MARK: Cambios

    /// Termina lo que estaba haciendo.
    private mutating func finish(at now: Instant, x: Int) -> Bool {
        switch state {
        case .idle:
            chooseNext(at: now, x: x)
            // Seguir quieta no reinicia la respiración.
            return state != .idle
        case .run:
            hide()
        case .sleep:
            // Al despertar vuelve a tener un rato por delante.
            notice(at: now)
            rest(at: now, x: x)
        case .walk where action.move.map { zone.behindNotch.contains($0.destination) } ?? false:
            stayHome(at: now)
        case .walk, .play, .react, .dance, .dragged, .hidden:
            rest(at: now, x: x)
        }
        return true
    }

    private mutating func chooseNext(at now: Instant, x: Int) {
        if isQuietTime { return fallAsleep(at: now) }
        if let ignoredSince, now - ignoredSince >= timing.sleepAfter * activity.factor { return fallAsleep(at: now) }

        let next = personality.next(after: history, activity: activity, canMove: canMove, using: &random)
        history = history.suffix(1) + [next]
        switch next {
        case .walk:
            // La mitad de las veces vuelve a casa. Si a este lado no hay adónde ir, siempre.
            if Bool.random(using: &random), let destination = zone.destination(from: x, using: &random) {
                walk(from: x, to: destination, at: now)
            } else {
                walk(from: x, to: zone.shelter(from: x), at: now)
            }
        case .play: isMusicPlaying && manifest[.dance] != nil ? startDancing(at: now) : startPlaying(at: now)
        case .sleep: fallAsleep(at: now)
        default: rest(at: now, x: x)
        }
    }

    /// Se queda quieta. Si está donde no se la ve, sale primero. Con la isla abierta, se esconde.
    private mutating func rest(at now: Instant, x: Int) {
        guard isVisible, !zone.spots.isEmpty else { return hide() }
        if isIslandOpen { return shelter(from: x, at: now) }
        guard zone.isSpot(x) else { return walkOut(from: x, at: now) }
        if isCelebrating { return startPlaying(at: now) }
        if wantsToDance { return startDancing(at: now) }
        begin(.idle, until: now + .seconds(Double.random(in: timing.idle, using: &random)))
    }

    /// Aparece, se esconde, o nada, según se pueda ver.
    private mutating func placeOrHide(at now: Instant, x: Int) -> Bool {
        guard isVisible else {
            // Aunque ya estuviera escondida: puede tener una hora de salida, y sin que se la vea no sale.
            let wasShown = state != .hidden
            hide()
            return wasShown
        }
        if isIslandOpen {
            guard state != .hidden, state != .dragged else { return false }
            shelter(from: x, at: now)
            return true
        }
        // Cerrar la isla no la saca de casa.
        guard state == .hidden || state == .run, !isAtHome else { return false }
        defer { resting = nil }
        notice(at: now)
        if let resting, resting.state == .hidden || zone.isSpot(x) {
            begin(resting.state, until: max(resting.until, now + timing.comeback))
        } else {
            rest(at: now, x: x)
        }
        return true
    }

    /// Corre a esconderse tras el notch.
    private mutating func shelter(from x: Int, at now: Instant) {
        guard !zone.behindNotch.contains(x) else { return hide() }
        move(.run, from: x, to: zone.shelter(from: x), at: now)
    }

    private mutating func adaptToZone(at now: Instant, x: Int) -> Bool {
        switch state {
        case .hidden:
            // Puede que ahora sí haya sitio.
            guard isVisible, !isIslandOpen, !isAtHome, !zone.spots.isEmpty else { return false }
            rest(at: now, x: zone.clamp(x))
        case .run, .dragged:
            return false
        case .walk:
            if let destination = action.move?.destination, zone.range.contains(x),
               zone.isSpot(destination) || zone.behindNotch.contains(destination) { return false }
            rest(at: now, x: x)
        case .idle, .play, .react, .sleep, .dance:
            // Un icono nuevo la ha dejado sin sitio.
            guard !zone.isSpot(x) else { return false }
            rest(at: now, x: x)
        }
        return true
    }

    /// Va adonde se la vea. Si a este lado ya no hay sitio, se esconde: luego saldrá por el otro.
    private mutating func walkOut(from x: Int, at now: Instant) {
        let sameSide = zone.spots.filter { ($0.lowerBound < 0) == (x < 0) }.flatMap { Array($0) }
        let destination = zone.destination(from: x, using: &random)
            ?? sameSide.min { abs($0 - x) < abs($1 - x) }
            ?? zone.shelter(from: x)
        guard zone.behindNotch.contains(x) else { return walk(from: x, to: destination, at: now) }
        // Tras el notch no anda: aparece en el borde por el que va a salir.
        let edge = zone.shelter(from: destination)
        walk(from: edge, to: destination, at: now)
        action.move?.from = edge
    }

    private mutating func walk(from x: Int, to destination: Int, at now: Instant) {
        move(.walk, from: x, to: destination, at: now)
    }

    private mutating func move(_ state: PetState, from x: Int, to destination: Int, at now: Instant) {
        let walkSpeed = manifest[.walk]?.speed ?? 16
        let speed = state == .run ? manifest[.run]?.speed ?? walkSpeed * timing.runFactor : walkSpeed
        // Sin animaciones no hay paseo: cambia de sitio.
        let duration = canMove ? Duration.seconds(Double(abs(destination - x)) / speed) : .zero
        begin(state, until: now + duration)
        action.facing = destination < x ? .left : .right
        action.move = PetAction.Move(destination: destination, duration: duration)
    }

    private mutating func startPlaying(at now: Instant) {
        isCelebrating = false
        playfulAllowedAt = now + timing.playfulCooldown
        repeatClip(.play, for: timing.play, at: now)
    }

    private mutating func startDancing(at now: Instant) {
        wantsToDance = false
        repeatClip(.dance, for: timing.dance, at: now)
    }

    /// Vueltas enteras, para no cortarlo a mitad de un salto.
    private mutating func repeatClip(_ state: PetState, for seconds: ClosedRange<Double>, at now: Instant) {
        let lap = clipDuration(state), length = Duration.seconds(Double.random(in: seconds, using: &random))
        let laps = (length / lap).rounded()
        begin(state, until: now + lap * max(1, laps))
    }

    private mutating func fallAsleep(at now: Instant) {
        guard !isQuietTime else { return begin(.sleep, until: nil) }
        begin(.sleep, until: now + .seconds(Double.random(in: timing.sleep, using: &random) / activity.factor))
    }

    /// Descansa tras el notch: no se dibuja nada hasta la próxima salida.
    private mutating func stayHome(at now: Instant) {
        begin(.hidden, until: now + .seconds(Double.random(in: timing.home, using: &random) / activity.factor))
        pointer = nil
    }

    /// Escondida porque quiere, con hora de salida. Oculta por otra causa no espera nada.
    private var isAtHome: Bool { state == .hidden && deadline != nil }

    private mutating func hide() {
        (isCelebrating, wantsToDance) = (false, false)
        begin(.hidden, until: nil)
        pointer = nil
    }

    private mutating func begin(_ state: PetState, until deadline: Instant?) {
        action = PetAction(state: state, facing: action.facing)
        self.deadline = deadline
    }

    // MARK: Cursor

    private mutating func pointerMoved(offset: Int, at now: Instant) {
        guard state == .idle || state == .play else { return }
        notice(at: now)
        guard state == .idle else { return }

        // Encima de ella no sabría a qué lado mirar.
        if abs(offset) > manifest.width / 3 { action.facing = offset < 0 ? .left : .right }

        if let pointer, now - pointer.last <= timing.pointerGap {
            self.pointer = (pointer.first, now)
            if canMove, now - pointer.first >= timing.playfulAfter, now >= playfulAllowedAt ?? now {
                self.pointer = nil
                startPlaying(at: now)
            }
        } else {
            pointer = (now, now)
        }
    }

    // MARK: Reglas

    private func canInterrupt(with new: PetState) -> Bool {
        isVisible && state != .hidden && new.priority > state.priority
    }

    private mutating func notice(at now: Instant) { ignoredSince = now }

    private func clipDuration(_ state: PetState) -> Duration { manifest[state]?.duration ?? .seconds(1) }
}
