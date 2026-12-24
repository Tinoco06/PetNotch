import IslandCore
import Testing

/// Isla con un reloj que avanza a mano y avisa al vencer cada plazo, como hace la app.
private struct Simulation {
    private(set) var state = IslandState()
    private(set) var now = ContinuousClock.now

    init(available: Bool = true) {
        if available { send(.available(true)) }
    }

    mutating func send(_ event: IslandState.Event) {
        state.handle(event, at: now)
    }

    mutating func wait(_ duration: Duration) {
        let end = now + duration
        while let deadline = state.deadline, deadline <= end {
            now = max(now, deadline)
            state.handle(.tick, at: now)
        }
        now = end
    }
}

private let volume = Activity(id: "volume", module: "volume", priority: .transient, duration: .milliseconds(1500))
private let music = Activity(id: "music", module: "media", priority: .ongoing, duration: nil)

@Suite("Estados de la isla")
struct IslandStateTests {
    @Test("Empieza oculta y reposa al haber notch")
    func availability() {
        var isla = Simulation(available: false)
        #expect(isla.state.phase == .hidden)
        isla.send(.available(true))
        #expect(isla.state.phase == .idle)
        #expect(isla.state.deadline == nil)
    }

    @Test("Una actividad temporal aparece y se retira sola")
    func transient() {
        var isla = Simulation()
        isla.send(.post(volume))
        #expect(isla.state.phase == .compact)
        isla.wait(.milliseconds(1499))
        #expect(isla.state.phase == .compact)
        isla.wait(.milliseconds(1))
        #expect(isla.state.phase == .idle)
        #expect(isla.state.deadline == nil)
    }

    @Test("El vistazo se abre al quedarse, no al pasar")
    func hover() {
        var isla = Simulation()
        isla.send(.pointer(inside: true))
        isla.wait(.milliseconds(249))
        #expect(isla.state.phase == .idle)
        isla.send(.pointer(inside: false))
        isla.wait(.seconds(5))
        #expect(isla.state.phase == .idle)

        isla.send(.pointer(inside: true))
        isla.wait(.milliseconds(250))
        #expect(isla.state.phase == .peek)
    }

    @Test("Un clic abre el panel desde cualquier fase visible", arguments: [IslandState.Phase.idle, .compact, .peek])
    func click(from phase: IslandState.Phase) {
        var isla = Simulation()
        if phase == .compact { isla.send(.post(music)) }
        if phase == .peek { isla.send(.pointer(inside: true)); isla.wait(.milliseconds(250)) }
        #expect(isla.state.phase == phase)
        isla.send(.click)
        #expect(isla.state.phase == .expanded)
        #expect(isla.state.deadline == nil)
    }

    @Test("Abierta se cierra al salir el cursor, y volver a tiempo lo evita", arguments: [true, false])
    func closing(expanded: Bool) {
        var isla = Simulation()
        isla.send(.pointer(inside: true))
        isla.wait(.milliseconds(250))
        if expanded { isla.send(.click) }
        let open = isla.state.phase

        isla.send(.pointer(inside: false))
        isla.wait(.milliseconds(299))
        #expect(isla.state.phase == open)
        isla.send(.pointer(inside: true))
        isla.wait(.seconds(10))
        #expect(isla.state.phase == open)

        isla.send(.pointer(inside: false))
        isla.wait(.milliseconds(300))
        #expect(isla.state.phase == .idle)
        #expect(isla.state.deadline == nil)
    }

    @Test("Un clic sin aviso previo del cursor también se cierra al salir")
    func clickBeforePointer() {
        var isla = Simulation()
        isla.send(.click)
        isla.send(.pointer(inside: false))
        isla.wait(.milliseconds(300))
        #expect(isla.state.phase == .idle)
    }

    @Test("Abierta con VoiceOver, no se cierra sola aunque el cursor esté lejos")
    func openWithoutPointer() {
        var isla = Simulation()
        isla.send(.open)
        // La app comprueba dónde está el cursor cada vez que la isla cambia de tamaño.
        isla.send(.pointer(inside: false))
        isla.wait(.seconds(60))
        #expect(isla.state.phase == .expanded)
        isla.send(.dismiss)
        #expect(isla.state.phase == .idle)
        #expect(isla.state.deadline == nil)

        isla.send(.open)
        isla.send(.pointer(inside: true))
        isla.send(.pointer(inside: false))
        isla.wait(.milliseconds(300))
        #expect(isla.state.phase == .idle)
    }

    @Test("Cerrada a mano, no se vuelve a abrir hasta que el cursor sale y entra")
    func dismissWithPointerInside() {
        var isla = Simulation()
        isla.send(.pointer(inside: true))
        isla.send(.click)
        isla.send(.dismiss)
        isla.send(.pointer(inside: true))
        isla.wait(.seconds(60))
        #expect(isla.state.phase == .idle)
        isla.send(.pointer(inside: false))
        isla.send(.pointer(inside: true))
        isla.wait(.milliseconds(250))
        #expect(isla.state.phase == .peek)
    }

    @Test("Mientras se escribe, irse con el cursor no la cierra; al terminar, si está fuera, sí")
    func holding() {
        var isla = Simulation()
        // Cerrada no hay nada que sujetar.
        isla.send(.hold(true))
        isla.send(.pointer(inside: true))
        isla.send(.click)
        isla.send(.hold(true))
        isla.send(.pointer(inside: false))
        isla.wait(.seconds(60))
        #expect(isla.state.phase == .expanded && isla.state.deadline == nil)
        isla.send(.hold(false))
        #expect(isla.state.phase == .expanded)
        isla.wait(.milliseconds(300))
        #expect(isla.state.phase == .idle)

        // Con el cursor dentro, sigue abierta hasta que salga.
        isla.send(.pointer(inside: true))
        isla.send(.click)
        isla.send(.hold(true))
        isla.send(.hold(false))
        isla.wait(.seconds(60))
        #expect(isla.state.phase == .expanded)
        isla.send(.pointer(inside: false))
        isla.wait(.milliseconds(300))
        #expect(isla.state.phase == .idle)
    }

    @Test("Cerrarla a mano o dejar de verse suelta lo que la sujetaba", arguments: [IslandState.Event.dismiss, .available(false)])
    func releasing(event: IslandState.Event) {
        var isla = Simulation()
        isla.send(.open)
        isla.send(.hold(true))
        isla.send(event)
        isla.send(.available(true))
        isla.send(.pointer(inside: true))
        isla.send(.click)
        isla.send(.pointer(inside: false))
        isla.wait(.milliseconds(300))
        #expect(isla.state.phase == .idle)
    }

    @Test("Un recordatorio con el Mac bloqueado sale al volver, y uno normal no")
    func missed() {
        var isla = Simulation()
        isla.send(.available(false))
        isla.send(.post(volume))
        isla.send(.post(Activity(id: "r", module: "x", priority: .critical, duration: .seconds(20), waitsToBeSeen: true)))
        isla.wait(.seconds(3600))
        #expect(isla.state.phase == .hidden)
        isla.send(.available(true))
        #expect(isla.state.phase == .compact && isla.state.activity?.id == "r")
        isla.wait(.seconds(20))
        #expect(isla.state.phase == .idle && isla.state.deadline == nil)
    }

    @Test("Con el panel abierto, una actividad no lo cambia y al cerrar se ve si sigue viva")
    func activityWhileExpanded() {
        var isla = Simulation()
        isla.send(.pointer(inside: true))
        isla.send(.click)
        isla.send(.post(volume))
        #expect(isla.state.phase == .expanded)
        #expect(isla.state.activity == volume)
        isla.send(.pointer(inside: false))
        isla.wait(.milliseconds(300))
        #expect(isla.state.phase == .compact)
        isla.wait(.milliseconds(1200))
        #expect(isla.state.phase == .idle)
    }

    @Test("Con música debajo, vuelve a ella tras el cambio de volumen")
    func returnsToOngoing() {
        var isla = Simulation()
        isla.send(.post(music))
        isla.send(.post(volume))
        #expect(isla.state.activity == volume)
        isla.wait(.milliseconds(1500))
        #expect(isla.state.phase == .compact)
        #expect(isla.state.activity == music)
        isla.send(.end("music"))
        #expect(isla.state.phase == .idle)
    }

    @Test("Al dejar de verse se oculta y olvida el cursor", arguments: IslandState.Phase.allCases)
    func hiding(from phase: IslandState.Phase) {
        var isla = Simulation()
        switch phase {
        case .hidden, .idle: break
        case .compact: isla.send(.post(volume))
        case .peek: isla.send(.pointer(inside: true)); isla.wait(.milliseconds(250))
        case .expanded: isla.send(.click)
        }
        isla.send(.available(false))
        #expect(isla.state.phase == .hidden)
        isla.send(.click)
        isla.send(.pointer(inside: true))
        #expect(isla.state.phase == .hidden)

        isla.wait(.seconds(2))
        #expect(isla.state.deadline == nil)
        isla.send(.available(true))
        #expect(isla.state.phase == .idle)
        isla.wait(.seconds(5))
        #expect(isla.state.phase == .idle)
    }

    @Test("50 aperturas y cierres rápidos acaban en reposo y sin nada pendiente")
    func rapidToggling() {
        var isla = Simulation()
        for step in 0..<50 {
            isla.send(.pointer(inside: true))
            isla.wait(.milliseconds(step * 7 % 320))
            isla.send(.click)
            #expect(isla.state.phase == .expanded)
            isla.send(.pointer(inside: false))
            isla.wait(.milliseconds(step * 13 % 320))
        }
        isla.wait(.milliseconds(300))
        #expect(isla.state.phase == .idle)
        #expect(isla.state.deadline == nil)
    }

    @Test("Con cualquier secuencia de eventos se cumplen las reglas", arguments: 0..<20)
    func randomEvents(seed: Int) {
        var random = SplitMix64(seed: UInt64(seed))
        var isla = Simulation()
        var available = true, inside = false, openedByHand = false, held = false
        let reminder = Activity(id: "r", module: "x", priority: .critical, duration: .seconds(2), waitsToBeSeen: true)
        let events: [IslandState.Event] = [
            .available(true), .available(false), .pointer(inside: true), .pointer(inside: false),
            .click, .open, .dismiss, .post(volume), .post(music), .end("music"), .endAll(module: "volume"), .tick,
            .hold(true), .hold(false), .focusMode(true), .focusMode(false), .post(reminder),
        ]
        for _ in 0..<500 {
            let event = events.randomElement(using: &random) ?? .tick
            let wasOpen = isla.state.phase.isOpen
            isla.send(event)
            switch event {
            // Al soltarla vuelve a depender del cursor.
            case .hold(let value): if wasOpen, value != held { held = value; if !value { openedByHand = false } }
            case .available(let value): available = value; if !value { inside = false }
            case .pointer(let value): if available { inside = value; if value { openedByHand = false } }
            case .click: if available { inside = true; openedByHand = false }
            case .open: if available { inside = false; openedByHand = true }
            default: break
            }
            #expect((isla.state.phase == .hidden) == !available)
            #expect((isla.state.phase == .compact) ? isla.state.activity != nil : true)
            #expect((isla.state.phase == .idle) ? isla.state.activity == nil : true)
            if !isla.state.phase.isOpen { held = false }
            // Abierta y sin cursor solo puede estar mientras corre el plazo de cierre, o si se escribe en ella.
            if isla.state.phase.isOpen, !inside, !openedByHand, !held { #expect(isla.state.deadline != nil) }

            isla.wait(.milliseconds(Int.random(in: 0...400, using: &random)))
            if let deadline = isla.state.deadline { #expect(deadline > isla.now) }
        }
        isla.send(.pointer(inside: false))
        isla.send(.dismiss)
        isla.send(.end("music"))
        isla.wait(.seconds(3))
        if !available { isla.send(.endAll(module: "x")) }
        #expect(isla.state.phase == (available ? .idle : .hidden))
        #expect(isla.state.deadline == nil)
    }
}

/// Generador con semilla, para que las secuencias se repitan.
struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
