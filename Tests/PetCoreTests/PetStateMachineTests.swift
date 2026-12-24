@testable import PetCore
import Testing

@Suite("Estados de la mascota")
struct PetStateMachineTests {
    @Test("Sale de detrás del notch, se para donde se la ve y descansa")
    func entrance() {
        var pet = PetSimulation(visible: false)
        #expect(pet.state == .hidden)
        #expect(pet.machine.deadline == nil)

        let action = pet.send(.visible(true))
        #expect(action?.state == .walk)
        // Desde el borde del notch, no desde el centro: detrás no se la ve.
        #expect(abs(pet.x) == PetZone.real.behindNotch.upperBound)
        pet.step()
        #expect(pet.state == .idle)
        #expect(PetZone.real.spots.contains { $0.contains(pet.x) })
    }

    @Test("Camina a la velocidad de su arte y mira hacia donde va", arguments: 0..<20)
    func walking(seed: Int) throws {
        let pet = PetSimulation(seed: UInt64(seed))
        let action = try #require(pet.actions.first)
        let move = try #require(action.move)
        let from = try #require(move.from)
        #expect(move.duration == .seconds(Double(abs(move.destination - from)) / 16))
        #expect(action.facing == (move.destination < 0 ? .left : .right))
    }

    @Test("Un clic la sobresalta, y después descansa donde estaba", arguments: [PetState.idle, .walk, .play, .sleep])
    func click(from state: PetState) {
        var pet = PetSimulation()
        pet.reach(state)
        pet.wait(.milliseconds(900))
        guard pet.state == state else { return }
        let x = pet.x
        #expect(pet.send(.click)?.state == .react)
        #expect(pet.x == x)
        pet.wait(.milliseconds(499))
        #expect(pet.state == .react)
        pet.wait(.milliseconds(1))
        // Si el clic la pilló tras el notch, sale; si no, se queda.
        #expect(pet.state == (PetZone.real.spots.contains { $0.contains(x) } ? .idle : .walk))
        #expect(pet.x == x)
    }

    @Test("Una ráfaga de clics no reinicia el sobresalto")
    func clickCooldown() {
        var pet = PetSimulation.calm()
        #expect(pet.send(.click) != nil)
        for _ in 0..<7 {
            pet.wait(.milliseconds(100))
            #expect(pet.send(.click) == nil)
        }
        #expect(pet.state == .idle)
        pet.wait(.milliseconds(100))
        #expect(pet.send(.click)?.state == .react)
    }

    @Test("El doble clic convierte el sobresalto en juego, en vueltas enteras")
    func doubleClick() throws {
        var pet = PetSimulation.calm()
        pet.send(.click)
        pet.wait(.milliseconds(150))
        #expect(pet.send(.doubleClick)?.state == .play)
        let seconds = try #require(pet.machine.deadline) - pet.now
        #expect((3...6).contains(seconds / .seconds(1)))
        #expect(seconds == .seconds((seconds / .seconds(1)).rounded()))
        #expect(pet.send(.doubleClick) == nil)
    }

    @Test("Sin que nadie le haga caso se duerme a los 45 s, y despierta sola")
    func sleepsWhenIgnored() {
        var pet = PetSimulation.calm()
        pet.send(.caress)
        let start = pet.now
        pet.waitUntil(.sleep)
        // Se duerme en el primer descanso pasado ese tiempo.
        #expect((45...57).contains((pet.now - start) / .seconds(1)))
        pet.wait(.seconds(119))
        #expect(pet.state == .sleep)
        pet.wait(.seconds(182))
        #expect(pet.state != .sleep)
    }

    @Test("Hacerle caso retrasa el sueño")
    func attention() {
        var pet = PetSimulation.calm()
        for i in 0..<60 {
            pet.wait(.seconds(5))
            pet.send(i.isMultiple(of: 2) ? .click : .pointerMoved(offset: 40))
            #expect(pet.state != .sleep)
        }
    }

    @Test("Mira hacia el cursor sin dejar de respirar")
    func looks() {
        var pet = PetSimulation.calm()
        let deadline = pet.machine.deadline
        let away: PetFacing = pet.machine.action.facing == .right ? .left : .right
        let action = pet.send(.pointerMoved(offset: away == .left ? -40 : 40))
        #expect(action == PetAction(state: .idle, facing: away))
        #expect(pet.machine.deadline == deadline)
        // Encima de ella no se gira.
        #expect(pet.send(.pointerMoved(offset: away == .left ? 5 : -5)) == nil)
    }

    @Test("El cursor moviéndose cerca la anima a jugar, como mucho una vez por minuto")
    func playful() {
        var pet = PetSimulation.calm()
        func tease(_ pet: inout PetSimulation, for tenths: Int) {
            for _ in 0..<tenths { pet.wait(.milliseconds(200)); pet.send(.pointerMoved(offset: 30)) }
        }
        tease(&pet, for: 7)
        #expect(pet.state == .idle)
        tease(&pet, for: 2)
        #expect(pet.state == .play)
        pet.waitUntil(.idle)
        tease(&pet, for: 200)
        #expect(pet.state == .idle)
        tease(&pet, for: 100)
        #expect(pet.actions.filter { $0.state == .play }.count == 2)
    }

    @Test("Un cursor que pasa de largo no la anima a jugar")
    func pointerPassingBy() {
        var pet = PetSimulation.calm()
        for _ in 0..<20 {
            pet.wait(.seconds(1))
            pet.send(.pointerMoved(offset: 30))
        }
        #expect(!pet.actions.contains { $0.state == .play })
    }

    @Test("Dormida no hace caso del cursor")
    func pointerWhileAsleep() {
        var pet = PetSimulation()
        pet.reach(.sleep)
        #expect(pet.send(.pointerMoved(offset: -40)) == nil)
        #expect(pet.state == .sleep)
    }
}

@Suite("Mascota y entorno")
struct PetSurroundingsTests {
    @Test("Al abrir la isla corre a esconderse y al cerrarla vuelve", arguments: [PetState.idle, .walk, .play, .react])
    func island(from state: PetState) {
        var pet = PetSimulation()
        pet.reach(state)
        let x = pet.x
        pet.send(.islandOpen(true))
        if pet.state == .run {
            // Hasta que deja de verse, y ni un paso más.
            let shelter = PetZone.real.shelter(from: x)
            #expect(pet.machine.action.move?.destination == shelter)
            #expect(pet.machine.action.move?.duration == .seconds(Double(abs(x - shelter)) / 40))
            #expect(pet.send(.click) == nil)
            pet.step()
        }
        #expect(pet.state == .hidden)
        #expect(pet.machine.deadline == nil)
        pet.wait(.seconds(3600))
        #expect(pet.state == .hidden)
        #expect(pet.send(.islandOpen(false))?.state == .walk)
        pet.step()
        #expect(pet.state == .idle)
    }

    @Test("Cerrar la isla mientras corre la deja donde está o la hace salir")
    func islandClosesQuickly() {
        var pet = PetSimulation.calm()
        pet.send(.islandOpen(true))
        pet.wait(.milliseconds(50))
        #expect(pet.state == .run)
        pet.send(.islandOpen(false))
        #expect([.idle, .walk].contains(pet.state))
    }

    @Test("Dormida no se despierta al abrir la isla, y si despierta con ella abierta se esconde")
    func islandWhileAsleep() {
        var pet = PetSimulation()
        pet.reach(.sleep)
        #expect(pet.send(.islandOpen(true)) == nil)
        pet.step()
        #expect(pet.state == .run)
        pet.step()
        #expect(pet.state == .hidden)

        pet = PetSimulation()
        pet.reach(.sleep)
        pet.send(.islandOpen(true))
        #expect(pet.send(.islandOpen(false)) == nil)
        #expect(pet.state == .sleep)
    }

    @Test("Cuando no se ve, no hace nada ni espera nada", arguments: PetState.allCases)
    func invisible(from state: PetState) {
        var pet = PetSimulation(manifest: futureMilo)
        pet.reach(state)
        #expect(pet.state == state)
        let x = pet.x
        pet.send(.visible(false))
        #expect(pet.state == .hidden)
        #expect(pet.machine.deadline == nil)
        for event: PetStateMachine.Event in [
            .click, .doubleClick, .caress, .pointerMoved(offset: 5), .grabbed, .released, .tick, .islandOpen(true),
            .zoneChanged(.narrow), .musicPlaying(false), .canMove(false), .canMove(true), .islandOpen(false),
        ] {
            #expect(pet.send(event) == nil)
        }
        #expect(pet.x == x)
        pet.send(.visible(true))
        #expect([.idle, .walk, .sleep].contains(pet.state))
    }

    @Test("Si deja de verse mientras descansa, al volver sigue descansando")
    func resumes() {
        var pet = PetSimulation()
        pet.reach(.sleep)
        let x = pet.x
        pet.send(.visible(false))
        #expect(pet.send(.visible(true))?.state == .sleep)
        #expect(pet.x == x)

        pet.goHome()
        pet.send(.visible(false))
        #expect(pet.machine.deadline == nil)
        pet.send(.visible(true))
        #expect(pet.state == .hidden)
        #expect(pet.machine.deadline != nil)
    }

    @Test("Cambiar mucho de escritorio no le impide volver a salir", arguments: 1...20)
    func comesOutDespiteSwitching(seed: Int) {
        var pet = PetSimulation(seed: UInt64(seed))
        pet.goHome()
        // Diez segundos en cada sitio: menos que cualquier descanso.
        var rounds = 0
        while pet.state == .hidden, rounds < 20 {
            pet.send(.visible(false))
            pet.wait(.seconds(10))
            pet.send(.visible(true))
            pet.wait(.seconds(10))
            rounds += 1
        }
        #expect(rounds <= 4)
    }

    @Test("Si su hora de salir llegó sin que se la viera, sale nada más volver")
    func comesOutAfterAbsence() {
        var pet = PetSimulation()
        pet.goHome()
        pet.send(.visible(false))
        pet.wait(.seconds(600))
        #expect(pet.state == .hidden)
        pet.send(.visible(true))
        pet.wait(.seconds(2))
        #expect(pet.state == .walk)
    }

    @Test("En casa no la molestan ni la isla ni los iconos, y sale cuando quiere")
    func home() {
        var pet = PetSimulation()
        pet.goHome()
        #expect(PetZone.real.behindNotch.contains(pet.x))
        let deadline = pet.machine.deadline
        for event: PetStateMachine.Event in [
            .islandOpen(true), .islandOpen(false), .zoneChanged(.narrow), .zoneChanged(.real), .click, .caress, .pointerMoved(offset: 9),
        ] {
            #expect(pet.send(event) == nil)
        }
        #expect(pet.machine.deadline == deadline)
        pet.step()
        #expect(pet.state == .walk)
    }

    @Test("Si le toca salir con la isla abierta, espera a que se cierre")
    func homeWithIslandOpen() {
        var pet = PetSimulation()
        pet.goHome()
        pet.send(.islandOpen(true))
        pet.step()
        #expect(pet.state == .hidden)
        #expect(pet.machine.deadline == nil)
        #expect(pet.send(.islandOpen(false))?.state == .walk)
    }

    @Test("Un icono nuevo la hace apartarse", arguments: [PetState.idle, .walk, .play, .react, .sleep, .dance])
    func zoneShrinks(from state: PetState) {
        for seed in 0..<40 {
            var pet = PetSimulation(manifest: futureMilo, seed: UInt64(seed))
            pet.reach(state)
            pet.send(.zoneChanged(.narrow))
            if !PetZone.narrow.range.contains(pet.x) { #expect(pet.state == .walk) }
            if let destination = pet.machine.action.move?.destination {
                #expect(PetZone.narrow.isSpot(destination) || PetZone.narrow.behindNotch.contains(destination))
            }
            pet.send(.musicPlaying(false))
            pet.waitUntil(.idle)
            #expect(PetZone.narrow.spots.contains { $0.contains(pet.x) })
        }
    }

    @Test("Sin sitio a los lados se queda escondida hasta que lo haya")
    func noRoom() {
        var pet = PetSimulation(zone: .none)
        #expect(pet.state == .hidden)
        #expect(pet.machine.deadline == nil)
        #expect(pet.send(.zoneChanged(.real))?.state == .walk)
    }

    @Test("Con Reducir movimiento no pasea ni juega: cambia de sitio y posa")
    func reducedMotion() {
        for seed in 0..<20 {
            var pet = PetSimulation(seed: UInt64(seed), visible: false)
            pet.send(.canMove(false))
            pet.send(.visible(true))
            for _ in 0..<200 {
                #expect(pet.machine.action.move?.duration ?? .zero == .zero)
                #expect(pet.state != .play)
                pet.step()
            }
        }
    }

    @Test("Activar Reducir movimiento a mitad de un paseo la deja quieta y a la vista")
    func reducedMotionWhileWalking() {
        var pet = PetSimulation()
        pet.wait(.seconds(1))
        #expect(pet.state == .walk)
        pet.send(.canMove(false))
        pet.step()
        #expect(pet.state == .idle)
        #expect(PetZone.real.spots.contains { $0.contains(pet.x) })
    }
}

@Suite("Estados para fases futuras")
struct PetFutureStatesTests {
    // MARK: Temporizador

    @Test("Con un temporizador se aparta de las alas, se duerme y no despierta hasta que acaba", arguments: 1...20)
    func quietTime(seed: Int) {
        var pet = PetSimulation(seed: UInt64(seed))
        pet.wait(.seconds(seed * 7))
        pet.send(.quietTime(true))
        pet.send(.zoneChanged(.winged))
        pet.wait(.seconds(180))
        #expect(pet.state == .sleep && pet.machine.deadline == nil)
        #expect(PetZone.winged.spots.contains { $0.contains(pet.x) })
        let drawn = pet.actions.count
        pet.wait(.seconds(3600))
        #expect(pet.state == .sleep && pet.actions.count == drawn)

        // Un clic la despierta un momento.
        pet.send(.click)
        #expect(pet.state == .react)
        pet.wait(.seconds(30))
        #expect(pet.state == .sleep)

        pet.send(.quietTime(false))
        pet.send(.zoneChanged(.real))
        #expect(pet.send(.celebrate)?.state == .play)
        pet.wait(.seconds(3600))
        #expect(pet.actions.count > drawn + 10)
    }

    @Test("Si se cancela, despierta sola y sin fiesta")
    func quietTimeCancelled() {
        var pet = PetSimulation.calm()
        pet.send(.quietTime(true))
        pet.waitUntil(.sleep)
        #expect(pet.send(.quietTime(false)) == nil)
        pet.wait(.seconds(3))
        #expect(pet.state == .idle)
    }

    @Test("Para celebrar sale de casa, pero no si no se la ve o la isla está abierta")
    func celebrate() {
        var pet = PetSimulation()
        pet.goHome()
        #expect(pet.send(.celebrate)?.state == .walk)
        pet.step()
        #expect(pet.state == .play)
        pet.goHome()
        pet.send(.visible(false))
        #expect(pet.send(.celebrate) == nil && pet.state == .hidden)
        pet.send(.visible(true))
        pet.waitUntil(.idle)
        pet.send(.islandOpen(true))
        #expect(pet.send(.celebrate) == nil)
    }

    @Test("Sin su clip, ni baila ni se deja arrastrar")
    func gated() {
        var pet = PetSimulation.calm()
        #expect(pet.send(.musicPlaying(true)) == nil)
        #expect(pet.send(.grabbed) == nil)
        #expect(pet.state == .idle)
    }

    @Test("Baila un rato con cada canción, y al parar la música lo deja")
    func dance() {
        var pet = PetSimulation.calm(manifest: futureMilo)
        #expect(pet.send(.musicPlaying(true))?.state == .dance)
        let start = pet.now
        pet.step()
        #expect(pet.state == .idle && (5...11).contains((pet.now - start) / .seconds(1)))
        // La siguiente canción empieza otro baile, también a mitad del anterior.
        #expect(pet.send(.musicPlaying(true))?.state == .dance)
        #expect(pet.send(.musicPlaying(true))?.state == .dance)
        #expect(pet.send(.doubleClick) == nil)
        #expect(pet.send(.musicPlaying(false))?.state == .idle)
    }

    @Test("Con una canción se despierta, sale de casa y, si estaba sobresaltada, espera a que se le pase")
    func danceFrom() {
        for state in [PetState.sleep, .play, .walk] {
            var pet = PetSimulation(manifest: futureMilo, seed: 3)
            pet.reach(state)
            pet.send(.musicPlaying(true))
            pet.waitUntil(.dance, steps: 2)
            #expect(pet.state == .dance, "\(state)")
        }
        var home = PetSimulation(manifest: futureMilo, seed: 3)
        home.goHome()
        #expect(home.send(.musicPlaying(true))?.state == .walk)
        home.step()
        #expect(home.state == .dance)

        var startled = PetSimulation.calm(manifest: futureMilo)
        startled.wait(.seconds(1))
        startled.send(.click)
        #expect(startled.send(.musicPlaying(true)) == nil)
        startled.step()
        #expect(startled.state == .dance)
    }

    @Test("Con el usuario concentrado, o la isla abierta, no baila")
    func noDance() {
        var busy = PetSimulation.calm(manifest: futureMilo)
        busy.send(.quietTime(true))
        #expect(busy.send(.musicPlaying(true)) == nil)
        busy.waitUntil(.sleep)
        #expect(busy.send(.musicPlaying(true)) == nil && busy.state == .sleep)

        var hidden = PetSimulation.calm(manifest: futureMilo)
        hidden.reach(.hidden)
        #expect(hidden.send(.musicPlaying(true)) == nil)
    }

    @Test("Con música, en vez de jugar baila")
    func dancesInsteadOfPlaying() {
        let playful = PetPersonality(idle: 1, walk: 0, play: 5, sleep: 0)
        var pet = PetSimulation(manifest: futureMilo, personality: playful, seed: 2)
        pet.reach(.dance)
        var seen: Set<PetState> = []
        for _ in 0..<60 { pet.step(); seen.insert(pet.state); if pet.state == .sleep { pet.send(.click) } }
        #expect(seen.contains(.dance) && !seen.contains(.play))
    }

    @Test("Arrastrarla manda sobre todo lo demás, y al soltarla vuelve a su zona")
    func drag() {
        var pet = PetSimulation.calm(manifest: futureMilo)
        #expect(pet.send(.grabbed)?.state == .dragged)
        for event: PetStateMachine.Event in [.click, .doubleClick, .caress, .musicPlaying(true), .musicPlaying(false), .islandOpen(true)] {
            #expect(pet.send(event) == nil)
        }
        pet.send(.released)
        #expect(pet.state == .run)
    }
}

@Suite("Mascota a largo plazo")
struct PetLongRunTests {
    /// Todo lo que le puede pasar, en cualquier orden.
    private static let events: [PetStateMachine.Event] = [
        .visible(true), .visible(true), .visible(true), .visible(false), .islandOpen(true), .islandOpen(false), .islandOpen(false),
        .click, .doubleClick, .caress, .pointerMoved(offset: -60), .pointerMoved(offset: 60), .pointerMoved(offset: 0),
        .zoneChanged(.real), .zoneChanged(.real), .zoneChanged(.narrow), .zoneChanged(.none), .canMove(true), .canMove(true),
        .canMove(false), .musicPlaying(true), .musicPlaying(false), .musicPlaying(false), .grabbed, .released, .released,
        .activityChanged(.active), .activityChanged(.quiet), .tick,
    ]

    @Test("10 000 cambios sin salir nunca de la zona ni pararse donde no se la ve", arguments: PetActivity.allCases)
    func staysInZone(activity: PetActivity) {
        var pet = PetSimulation(activity: activity, seed: 7)
        for _ in 0..<10_000 {
            pet.step()
            #expect(PetZone.real.range.contains(pet.x))
            #expect(pet.machine.deadline != nil)
            if let move = pet.machine.action.move {
                #expect(PetZone.real.range.contains(move.destination))
            } else {
                #expect(PetZone.real.isSpot(pet.x) || pet.state == .hidden)
            }
        }
        #expect(Set(pet.actions.map(\.state)) == [.idle, .walk, .play, .sleep, .hidden])
    }

    /// Antes cruzaba el notch andando: más de cinco segundos de animación que nadie veía.
    @Test("Detrás del notch nunca se anima nada", arguments: PetActivity.allCases)
    func nothingBehindTheNotch(activity: PetActivity) {
        let behind = PetZone.real.behindNotch
        var pet = PetSimulation(activity: activity, seed: 3), x = 0
        var sides: Set<Bool> = []
        for _ in 0..<10_000 {
            x = pet.x
            pet.step()
            guard let action = pet.actions.last else { continue }
            if let move = action.move {
                let from = move.from ?? x
                // Ningún tramo por dentro: como mucho empieza o acaba justo en el borde.
                #expect(abs(from) >= behind.upperBound && abs(move.destination) >= behind.upperBound)
                #expect((from < 0) == (move.destination < 0))
                sides.insert(move.destination < 0)
            } else if action.state != .hidden {
                #expect(!behind.contains(pet.x))
            }
        }
        // Y aun así usa los dos lados.
        #expect(sides == [true, false])
    }

    @Test("Con cualquier secuencia de eventos se cumplen las reglas", arguments: 0..<30)
    func randomEvents(seed: Int) {
        var random = SeededGenerator(seed: UInt64(seed))
        var pet = PetSimulation(manifest: seed.isMultiple(of: 2) ? milo : futureMilo, seed: UInt64(seed))
        var visible = true, zone = PetZone.real

        for _ in 0..<2_000 {
            let event = Self.events.randomElement(using: &random) ?? .tick
            pet.send(event)
            if case .visible(let value) = event { visible = value }
            if case .zoneChanged(let value) = event { zone = value }

            if !visible { #expect(pet.state == .hidden) }
            if pet.state == .hidden {
                // Con hora de salida solo si está en casa por gusto.
                if !visible { #expect(pet.machine.deadline == nil) }
            } else if pet.state == .dragged {
                #expect(pet.machine.deadline == nil)
            } else {
                #expect(pet.machine.deadline != nil)
            }
            if pet.state == .walk, let destination = pet.machine.action.move?.destination {
                #expect(zone.isSpot(destination) || zone.behindNotch.contains(destination))
            }
            #expect(pet.machine.action.move == nil || pet.state == .walk || pet.state == .run)

            pet.wait(.milliseconds(Int.random(in: 0...4000, using: &random)))
            if let deadline = pet.machine.deadline { #expect(deadline > pet.now) }
        }
    }

    /// Tiempo en cada estado, sin que nadie le haga caso.
    private func shares(_ activity: PetActivity) -> [PetState: Double] {
        var pet = PetSimulation(activity: activity, seed: 11)
        let start = pet.now
        var spent: [PetState: Duration] = [:]
        while pet.now - start < .seconds(200 * 3600) {
            let state = pet.state, before = pet.now
            pet.step()
            spent[state, default: .zero] += pet.now - before
        }
        return spent.mapValues { $0 / (pet.now - start) }
    }

    @Test("Nunca se duerme, se sienta ni juega con una parte tras el notch", arguments: 1...40)
    func neverHalfHidden(seed: Int) {
        var pet = PetSimulation(seed: UInt64(seed))
        // Medio notch y medio lienzo, en píxeles de arte.
        let clear = 184 / 2 / 1.5 + 16
        for i in 0..<400 {
            pet.step()
            // Alguien la molesta de vez en cuando, también a mitad de un paseo.
            if i.isMultiple(of: 7) { pet.wait(.milliseconds(700)); pet.send(.click) }
            if [.sleep, .idle, .play].contains(pet.state) { #expect(abs(Double(pet.x)) >= clear) }
        }
    }

    /// Dormida y escondida casi no gasta: por eso se vigila lo demás.
    @Test("La actividad se nota, y casi todo el tiempo descansa", arguments: [
        (PetActivity.quiet, 0.02...0.08), (.normal, 0.08...0.18), (.active, 0.10...0.22),
    ])
    func timeAwake(activity: PetActivity, expected: ClosedRange<Double>) {
        let shares = shares(activity)
        let awake = [PetState.idle, .walk, .play].reduce(0) { $0 + (shares[$1] ?? 0) }
        #expect(expected.contains(awake), "\(activity): \(shares)")
        #expect((shares[.sleep] ?? 0) > (shares[.hidden] ?? 0))
    }

    @Test("La misma semilla da la misma vida, y otra semilla, otra")
    func seeds() {
        func life(_ seed: UInt64) -> [PetAction] {
            var pet = PetSimulation(seed: seed)
            for _ in 0..<300 { pet.step() }
            return pet.actions
        }
        #expect(life(3) == life(3))
        #expect(life(3) != life(4))
    }
}
