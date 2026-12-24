import PetCore

/// El manifiesto de Milo, con lo justo para la máquina de estados.
let milo = PetManifest(id: "milo", name: "Milo", canvas: [32, 22], clips: [
    "idle": .init(file: "idle.png", frames: 6, fps: 4, loop: true),
    "walk": .init(file: "walk.png", frames: 6, fps: 8, loop: true, speed: 16),
    "play": .init(file: "play.png", frames: 8, fps: 8, loop: true),
    "react": .init(file: "react.png", frames: 5, fps: 10, loop: false),
    "sleep": .init(file: "sleep.png", frames: 4, fps: 2, loop: true),
])

/// Milo con el arte de F7 y F8.
let futureMilo: PetManifest = {
    var manifest = milo
    manifest.clips["dance"] = .init(file: "dance.png", frames: 8, fps: 8, loop: true)
    manifest.clips["dragged"] = .init(file: "dragged.png", frames: 2, fps: 4, loop: true)
    return manifest
}()

extension PetZone {
    /// La del equipo real: notch de 184 pt, 50 pt a la izquierda y hueco de sobra a la derecha.
    static let real = PetZone(notchWidth: 184, left: 50, right: 132, petWidth: 32, pixel: 1.5)
    /// Un icono nuevo ha dejado 20 pt a la derecha.
    static let narrow = PetZone(notchWidth: 184, left: 50, right: 20, petWidth: 32, pixel: 1.5)
    /// Con las alas de la isla fuera: 36 pt a la izquierda y 60 a la derecha.
    static let winged = PetZone(
        notchWidth: 184, left: 50, right: 132, leftCover: 36, rightCover: 60, petWidth: 32, pixel: 1.5
    )
    static let none = PetZone(notchWidth: 184, left: 0, right: 0, petWidth: 32, pixel: 1.5)
}

/// Mascota con un reloj que avanza a mano, que camina como el dibujo y avisa al vencer cada plazo.
struct PetSimulation {
    private(set) var machine: PetStateMachine
    private(set) var now = ContinuousClock.now
    /// Lo que se ha ido dibujando.
    private(set) var actions: [PetAction] = []

    private var origin = 0
    private var move: (start: ContinuousClock.Instant, step: PetAction.Move)?

    init(
        manifest: PetManifest = milo,
        zone: PetZone = .real,
        personality: PetPersonality = .standard,
        activity: PetActivity = .normal,
        seed: UInt64 = 1,
        visible: Bool = true
    ) {
        machine = PetStateMachine(
            manifest: manifest, zone: zone, personality: personality, activity: activity, seed: seed
        )
        if visible { send(.visible(true)) }
    }

    /// La que solo se queda quieta, para que el sorteo no estorbe.
    static func calm(manifest: PetManifest = milo, zone: PetZone = .real) -> PetSimulation {
        let personality = PetPersonality(idle: 1, walk: 0, play: 0, sleep: 0)
        var pet = PetSimulation(manifest: manifest, zone: zone, personality: personality)
        pet.waitUntil(.idle)
        return pet
    }

    var state: PetState { machine.state }

    var x: Int {
        guard let move else { return origin }
        guard move.step.duration > .zero else { return move.step.destination }
        let progress = min(1, (now - move.start) / move.step.duration)
        return origin + Int((Double(move.step.destination - origin) * progress).rounded())
    }

    @discardableResult
    mutating func send(_ event: PetStateMachine.Event) -> PetAction? {
        let x = x
        guard let action = machine.handle(event, at: now, x: x) else { return nil }
        origin = action.move?.from ?? x
        move = action.move.map { (now, $0) }
        actions.append(action)
        return action
    }

    mutating func wait(_ duration: Duration) {
        let end = now + duration
        while let deadline = machine.deadline, deadline <= end {
            now = max(now, deadline)
            send(.tick)
        }
        now = end
    }

    /// Avanza hasta el siguiente cambio, si lo hay.
    mutating func step() {
        guard let deadline = machine.deadline else { return }
        now = max(now, deadline)
        send(.tick)
    }

    mutating func waitUntil(_ state: PetState, steps: Int = 2000) {
        for _ in 0..<steps where self.state != state { step() }
    }

    /// Espera a que se retire a descansar tras el notch por su cuenta.
    mutating func goHome() {
        for _ in 0..<2000 where !(state == .hidden && machine.deadline != nil) { step() }
    }

    /// Lleva a la mascota a un estado por el camino normal.
    mutating func reach(_ state: PetState) {
        switch state {
        case .hidden: send(.islandOpen(true)); waitUntil(.hidden)
        case .run: waitUntil(.idle); send(.islandOpen(true))
        case .react: waitUntil(.idle); wait(.seconds(1)); send(.click)
        case .play: reach(.react); send(.doubleClick)
        case .dance: send(.musicPlaying(true)); waitUntil(.dance)
        case .dragged: send(.grabbed)
        case .walk: if self.state != .walk { waitUntil(.walk) }
        case .idle, .sleep: waitUntil(state)
        }
    }
}
