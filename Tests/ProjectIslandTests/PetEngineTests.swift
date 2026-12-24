import AppKit
import IslandCore
import PetCore
@testable import ProjectIsland
import Testing

/// Apunta lo que se le pide dibujar.
private final class FakeRenderer: PetRenderer {
    var x = 0
    var spriteFrame = CGRect.zero
    var log: [String] = []
    func play(_ clip: PetSprites.Clip, rate: Double) { log.append("play \(clip.steps.count) ×\(rate)") }
    func face(_ facing: PetFacing) { log.append("face \(facing)") }
    func move(to x: Int, duration: TimeInterval) { log.append("move \(x) \(duration)") }
    func stop() { log.append("stop") }
    func hide() { log.append("hide") }
}

@Suite("Animador")
struct PetAnimatorTests {
    private let renderer = FakeRenderer()
    private let animator: PetAnimator

    init() throws {
        animator = PetAnimator(sprites: try PetAssetManager.load(miloFolder), renderer: renderer)
    }

    private func show(_ action: PetAction) -> [String] {
        renderer.log = []
        animator.show(action)
        return renderer.log
    }

    @Test("Andar va a la velocidad de su dibujo, y correr es andar más deprisa")
    func rates() {
        #expect(show(PetAction(state: .walk, facing: .right, move: .init(destination: 80, duration: .seconds(5))))
            == ["stop", "face right", "play 6 ×1.0", "move 80 5.0"])
        renderer.x = 80
        #expect(show(PetAction(state: .run, facing: .left, move: .init(destination: 0, duration: .seconds(2))))
            == ["stop", "face left", "play 6 ×2.5", "move 0 2.0"])
    }

    @Test("Girarse a mirar no reinicia la animación")
    func turning() {
        #expect(show(PetAction(state: .idle, facing: .right)) == ["stop", "face right", "play 42 ×1.0"])
        #expect(show(PetAction(state: .idle, facing: .left)) == ["stop", "face left"])
    }

    @Test("Cada paseo empieza con las patas en su sitio, aunque venga de otro")
    func walkingTwice() {
        _ = show(PetAction(state: .walk, facing: .right, move: .init(destination: 80, duration: .seconds(5))))
        #expect(show(PetAction(state: .walk, facing: .left, move: .init(destination: -80, duration: .seconds(5))))
            == ["stop", "face left", "play 6 ×1.0", "move -80 5.0"])
    }

    @Test("Un segundo sobresalto se vuelve a ver entero")
    func reactTwice() {
        _ = show(PetAction(state: .react, facing: .right))
        #expect(show(PetAction(state: .react, facing: .right)).contains("play 5 ×1.0"))
    }

    @Test("El dibujo con letras no se refleja")
    func letters() {
        #expect(show(PetAction(state: .sleep, facing: .left)).contains("face right"))
    }

    @Test("Con Reducir movimiento solo hay poses")
    func still() {
        _ = show(PetAction(state: .idle, facing: .right))
        animator.isStill = true
        #expect(show(PetAction(state: .idle, facing: .right)).contains("play 42 ×0.0"))
    }

    @Test("Al salir de detrás del notch aparece en su borde, sin andar por dentro")
    func emerging() {
        #expect(show(PetAction(state: .walk, facing: .right, move: .init(destination: 80, duration: .seconds(5), from: 45)))
            .prefix(2) == ["stop", "move 45 0.0"])
    }

    @Test("Escondida, o sin dibujo para ese estado, no se ve nada")
    func hidden() {
        #expect(show(PetAction(state: .hidden, facing: .right)) == ["hide"])
        #expect(show(PetAction(state: .dragged, facing: .right)) == ["hide"])
        #expect(show(PetAction(state: .idle, facing: .right)).contains("play 42 ×1.0"))
    }
}

@Suite("Gestos sobre la mascota")
struct PetInteractionTests {
    private final class Log { var events: [PetStateMachine.Event] = []; var cursor: CGPoint?; var looks = 0 }
    private let log = Log()
    private let view = PetView(frame: CGRect(x: 0, y: 0, width: 704, height: 153))
    private let manager: PetInteractionManager
    private let sprite = CGRect(x: 400, y: 122, width: 36, height: 30)
    private let start = ContinuousClock.now

    init() {
        manager = PetInteractionManager(
            view: view, pixel: 1.5,
            locate: { [log] _ in log.looks += 1; return log.cursor },
            send: { [log] in log.events.append($0) }
        )
        manager.update(for: .idle, sprite: sprite)
    }

    @Test("Un clic la sobresalta, dos la animan a jugar y más no hacen nada")
    func clicks() {
        for count in 1...5 { view.onClick(count) }
        #expect(log.events == [.click, .doubleClick])
    }

    @Test("Dice hacia dónde queda el cursor, y solo cuando se mueve")
    func watching() async throws {
        log.cursor = CGPoint(x: 478, y: 100)
        manager.update(for: .idle, sprite: sprite)
        try await eventually { log.events == [.pointerMoved(offset: 40)] }
        log.cursor = CGPoint(x: 358, y: 100)
        try await eventually { log.events.last == .pointerMoved(offset: -40) }
        #expect(log.events.count == 2)
    }

    @Test("Mira como mucho cinco veces por segundo, y deja de mirar cuando el cursor se va")
    func rate() async throws {
        log.cursor = CGPoint(x: 478, y: 100)
        manager.update(for: .idle, sprite: sprite)
        log.looks = 0
        let start = ContinuousClock.now
        while log.looks < 4 {
            // Siempre en movimiento: es cuando más mira.
            log.cursor?.x += 1
            try await Task.sleep(for: .milliseconds(5))
        }
        #expect(ContinuousClock.now - start >= .milliseconds(750))
        log.cursor = nil
        let looks = log.looks
        try await eventually { log.looks > looks }
        try await Task.sleep(for: .milliseconds(300))
        #expect(log.looks == looks + 1)
    }

    @Test("Sin el cursor cerca no mira nunca")
    func idleCost() async throws {
        log.looks = 0
        try await Task.sleep(for: .milliseconds(300))
        #expect(log.looks == 0)
    }

    @Test("Mover el cursor encima un rato es una caricia")
    func caress() {
        for i in 0..<5 {
            manager.pointerMoved(to: CGPoint(x: 405 + i * 5, y: 130), at: start + .milliseconds(210) * i)
        }
        #expect(log.events == [.caress])
    }

    @Test("Dejarlo quieto encima, o pasar por encima, no")
    func notCaress() {
        for i in 0..<3 { manager.pointerMoved(to: CGPoint(x: 410 + i, y: 130), at: start + .seconds(3) * i) }
        #expect(log.events.isEmpty)
    }

    @Test("Solo vigila lo que hace falta en cada estado")
    func regions() {
        func tracked(_ state: PetState) -> NSRect? {
            manager.update(for: state, sprite: sprite)
            return view.trackingAreas.first?.rect
        }
        #expect(tracked(.idle) == CGRect(x: 280, y: 2, width: 276, height: 151))
        #expect(tracked(.sleep) == sprite)
        for state in [PetState.walk, .run, .hidden, .dragged] { #expect(tracked(state) == nil) }
        #expect(tracked(.play) != nil)
        #expect(view.trackingAreas.count == 1)
    }

    @Test("Dormida no le importa el cursor de alrededor")
    func asleep() {
        manager.update(for: .sleep, sprite: sprite)
        manager.pointerMoved(to: CGPoint(x: 478, y: 100), at: start)
        #expect(log.events.isEmpty)
    }

    @Test("VoiceOver no la anuncia")
    func accessibility() {
        #expect(!view.isAccessibilityElement())
        #expect(view.isAccessibilityHidden())
    }
}

@Suite("Motor de la mascota")
struct PetEngineTests {
    /// Si la ventana se puede ver. En las pruebas lo decidimos nosotros.
    private final class World { var sight = WindowSight.clear; var gap: CGFloat = 264; var measures = 0 }
    private let world = World()
    private let sprites: PetSprites
    private let stage: PetStage

    init() throws {
        sprites = try PetAssetManager.load(miloFolder)
        stage = PetStage(geometry: try farAway(), manifest: sprites.manifest, renderPixels: nil)
    }

    private func makeEngine(seed: UInt64 = 1) -> PetEngine {
        PetEngine(
            sprites: sprites, stage: stage, activity: .normal, isDisplayAwake: true, seed: seed,
            sight: { [world] _ in world.sight }, measureGap: { [world] in world.measures += 1; return world.gap }
        )
    }

    private func animations(of engine: PetEngine) -> Set<String> {
        func all(_ layer: CALayer) -> [String] { (layer.animationKeys() ?? []) + (layer.sublayers ?? []).flatMap(all) }
        return Set(engine.view.layer.map(all) ?? [])
    }

    @Test("Al empezar sale de detrás del notch, sin quitar el foco")
    func start() throws {
        let engine = makeEngine()
        engine.start()
        defer { engine.stop() }
        let window = try #require(engine.view.window)
        #expect(window.frame == stage.window)
        #expect(window.level == .pet)
        #expect(!window.canBecomeKey)
        #expect(engine.state == .walk)
        #expect(animations(of: engine) == ["walk", "frames"])
    }

    @Test("Si deja de verse no queda ninguna animación, y al volver sigue su vida")
    func pausing() {
        let engine = makeEngine()
        engine.start()
        defer { engine.stop() }
        engine.isDisplayAwake = false
        #expect(engine.state == .hidden)
        #expect(animations(of: engine).isEmpty)
        engine.isDisplayAwake = true
        #expect(engine.state != .hidden)

        world.sight = .gone
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        #expect(engine.state == .hidden)
        #expect(animations(of: engine).isEmpty)
    }

    /// macOS avisa dos veces de cada cambio de escritorio: al empezar el gesto y al terminar.
    private func spaceChanged(_ sight: WindowSight) {
        world.sight = sight
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
    }

    @Test("Un gesto entre escritorios que se cancela no la hace parpadear")
    func cancelledSwipe() async throws {
        let engine = makeEngine()
        engine.start()
        defer { engine.stop() }
        let before = animations(of: engine)
        spaceChanged(.leaving)
        #expect(engine.state == .walk)
        spaceChanged(.clear)
        #expect(engine.state == .walk)
        #expect(animations(of: engine) == before)
        // Y lo que quedaba pendiente se ha anulado.
        try await Task.sleep(for: .milliseconds(2200))
        #expect(engine.state != .hidden)
    }

    @Test("Al irse a pantalla completa sigue a la vista hasta el final del gesto, y para")
    func swipeToFullScreen() {
        let engine = makeEngine()
        engine.start()
        defer { engine.stop() }
        spaceChanged(.leaving)
        #expect(engine.state == .walk)
        spaceChanged(.gone)
        #expect(engine.state == .hidden)
        #expect(animations(of: engine).isEmpty)
        // Al volver, macOS dice que se ve antes de terminar el gesto: ya está ahí.
        spaceChanged(.arriving)
        #expect(engine.state != .hidden)
    }

    @Test("Al volver de pantalla completa no mira los iconos hasta que están en su sitio")
    func menuBarStillEmpty() async throws {
        let engine = makeEngine()
        engine.start()
        defer { engine.stop() }
        spaceChanged(.gone)
        let before = world.measures
        world.gap = 0
        spaceChanged(.arriving)
        // Un gesto lento: más que lo que se espera a los iconos.
        try await Task.sleep(for: .milliseconds(1200))
        #expect(world.measures == before)
        world.gap = 264
        spaceChanged(.clear)
        #expect(world.measures == before)
        try await eventually { world.measures > before }
    }

    @Test("Con la sesión bloqueada se para a los dos segundos")
    func locked() async throws {
        let engine = makeEngine()
        engine.start()
        defer { engine.stop() }
        spaceChanged(.leaving)
        try await eventually { engine.state == .hidden }
        #expect(animations(of: engine).isEmpty)
    }

    @Test("Sin animaciones se queda en poses, y al encenderlas se mueve")
    func withoutAnimations() {
        let engine = makeEngine()
        engine.isAnimated = false
        engine.start()
        defer { engine.stop() }
        #expect(!animations(of: engine).contains("walk") && !animations(of: engine).contains("frames"))
        engine.isAnimated = true
        #expect(animations(of: engine).contains("frames"))
    }

    @Test("Un clic interrumpe el paseo y la deja donde estaba")
    func clickWhileWalking() async throws {
        let engine = makeEngine()
        engine.start()
        defer { engine.stop() }
        engine.view.onClick(1)
        #expect(engine.state == .react)
        #expect(animations(of: engine) == ["frames"])
        // El sobresalto pilló a Milo tras el notch: después sale.
        try await eventually { engine.state == .walk }
    }

    @Test("Los clics llegan desde la ventana: uno la sobresalta y dos la ponen a jugar")
    func realClicks() throws {
        let engine = makeEngine()
        engine.start()
        defer { engine.stop() }
        let window = try #require(engine.view.window)
        let middle = CGPoint(x: window.frame.width / 2, y: 16)
        try press(middle, in: window)
        #expect(engine.state == .react)
        try press(middle, in: window, clickCount: 2)
        #expect(engine.state == .play)
        try press(middle, in: window, clickCount: 3)
        #expect(engine.state == .play)
    }

    @Test("Con la isla abierta se esconde y no anima nada")
    func islandOpen() async throws {
        let engine = makeEngine()
        engine.start()
        defer { engine.stop() }
        engine.setIslandOpen(true)
        try await eventually { engine.state == .hidden }
        #expect(animations(of: engine).isEmpty)
        engine.setIslandOpen(false)
        #expect(engine.state == .walk)
    }

    @Test("Sin sitio en la barra de menús no sale por la derecha", arguments: 0..<10)
    func noRoomOnTheRight(seed: Int) {
        world.gap = 0
        let engine = makeEngine(seed: UInt64(seed))
        engine.start()
        defer { engine.stop() }
        #expect(engine.state == .walk)
        let walk = engine.view.layer?.sublayers?.first?.animation(forKey: "walk") as? CAKeyframeAnimation
        let end = walk?.values?.last as? CGFloat
        #expect((end ?? .infinity) < stage.origin.x)
    }

    @Test("Al pararla se libera entera, también a mitad de un paseo")
    func release() async throws {
        weak var engine: PetEngine?
        weak var view: PetView?
        weak var window: NSWindow?
        autoreleasepool {
            let strong = makeEngine()
            strong.start()
            strong.view.onClick(1)
            engine = strong
            view = strong.view
            window = strong.view.window
            #expect(window != nil)
            strong.stop()
        }
        try await eventually { engine == nil && view == nil && window == nil }
    }
}

@Suite("Encender y apagar la mascota", .serialized)
struct PetHostTests {
    private let settings = SettingsStore(defaults: MemoryDefaults())
    private let awake: ScreenState

    init() throws {
        awake = ScreenState(geometry: try farAway(), isAwake: true)
    }

    private func makeHost(load: @escaping (URL) throws -> PetSprites = { try PetAssetManager.load($0) }) -> PetHost {
        PetHost(settings: settings, breeds: PetAssetManager.breeds(in: petFolder), load: load) {
            PetEngine(sprites: $0, stage: $1, activity: $2, isDisplayAwake: $3, sight: { _ in .clear }, measureGap: { 264 })
        }
    }

    @Test("Existe solo con notch, encendida y sin esconder")
    func lifecycle() {
        let host = makeHost()
        #expect(host.engine == nil)
        host.update(awake)
        #expect(host.engine != nil)
        host.update(ScreenState(geometry: nil, isAwake: true))
        #expect(host.engine == nil)
        host.update(awake)
        host.isEnabled = false
        #expect(host.engine == nil)
        #expect(!settings.isPetEnabled)
        host.update(awake)
        #expect(host.engine == nil)
        host.isEnabled = true
        #expect(host.engine != nil)
        host.stop()
    }

    @Test("Un aviso de pantalla sin cambios no la reinicia; otra resolución, sí")
    func screenChanges() throws {
        let host = makeHost()
        host.update(awake)
        let engine = host.engine
        host.update(ScreenState(geometry: awake.geometry, isAwake: false))
        #expect(host.engine === engine)
        #expect(engine?.state == .hidden)
        host.update(awake)
        #expect(engine?.state != .hidden)

        let other = NotchGeometry(ScreenMetrics(
            frame: CGRect(x: -30_000, y: 0, width: 1440, height: 932), topInset: 28,
            leftAuxWidth: 642, rightAuxWidth: 642, scale: 2
        ))
        host.update(ScreenState(geometry: other, isAwake: true))
        #expect(host.engine !== engine)
        #expect(host.engine?.stage.pixel == 1)
        host.stop()
    }

    @Test("Escondida un rato, vuelve sola")
    func hideForAWhile() async throws {
        let host = makeHost()
        host.update(awake)
        host.hide(for: .milliseconds(50))
        #expect(host.engine == nil)
        #expect(host.isAway)
        host.update(awake)
        #expect(host.engine == nil)
        #expect(settings.isPetEnabled)
        try await eventually(within: .seconds(8)) { host.engine != nil }
        #expect(!host.isAway)
        host.stop()
    }

    @Test("Nace escondida si la isla ya está abierta")
    func bornWithIslandOpen() async throws {
        let host = makeHost()
        host.setIslandOpen(true)
        host.update(awake)
        try await eventually { host.engine?.state == .hidden }
        host.setIslandOpen(false)
        #expect(host.engine?.state == .walk)
        host.stop()
    }

    @Test("Con dos módulos ocupando las alas, no vuelve hasta que acaban los dos")
    func twoQuietModules() throws {
        let host = makeHost()
        host.update(awake)
        defer { host.stop() }
        host.hear(.quietTime(true, by: "a"))
        host.hear(.quietTime(true, by: "b"))
        host.hear(.quietTime(false, by: "a"))
        #expect(host.engine?.isQuietTime == true)
        host.hear(.quietTime(false, by: "b"))
        #expect(host.engine?.isQuietTime == false)
    }

    @Test("Al elegir otra sale la nueva, y se recuerda")
    func choosing() throws {
        let host = makeHost()
        host.update(awake)
        #expect(host.name == "Milo")
        let first = host.engine
        let menu = try #require(PetMenu.items(for: host)[1].submenu)
        #expect(menu.items.map(\.title) == ["Milo", "Coco", "Nori", "Pipo", "Tango"])
        let tango = try #require(menu.items.last)
        _ = tango.target?.perform(tango.action)
        #expect(host.name == "Tango")
        #expect(host.engine != nil && host.engine !== first)
        #expect(makeHost().name == "Tango")

        // Apagada, elegir no la enciende.
        host.isEnabled = false
        host.breed = host.breeds.first
        #expect(host.engine == nil)
        // Si la elegida ya no existe, vuelve la primera.
        settings.petID = "ya-no-esta"
        #expect(makeHost().name == "Milo")
    }

    @Test("Sin su arte no aparece y el menú dice por qué")
    func missingArt() {
        let host = makeHost { _ in throw PetManifestError("walk.png is missing or isn’t an image.") }
        host.update(awake)
        #expect(host.engine == nil)
        let items = PetMenu.items(for: host)
        #expect(items.first?.subtitle == "walk.png is missing or isn’t an image.")
        host.stop()
    }

    @Test("El menú cambia la actividad, la esconde y la apaga")
    func menu() throws {
        let host = makeHost()
        host.update(awake)
        func items() -> [NSMenuItem] { PetMenu.items(for: host) }
        func choose(_ item: NSMenuItem?) { _ = item?.target?.perform(item?.action) }

        #expect(items().map(\.title) == ["Milo", "Choose pet", "Activity", "Hide for 1 hour"])
        #expect(items()[2].submenu?.items.map(\.state) == [.off, .on, .off])
        choose(items()[2].submenu?.items.last)
        #expect(settings.petActivity == .active)
        choose(items()[3])
        #expect(host.isAway)
        #expect(items()[3].title == "Show Milo")
        choose(items()[3])
        #expect(host.engine != nil)
        choose(items()[0])
        #expect(!host.isEnabled)
        #expect(items().map(\.title) == ["Milo"])
        host.stop()
    }
}
