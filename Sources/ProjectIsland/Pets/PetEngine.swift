import AppKit
import os
import PetCore

/// Da vida a la mascota: une la máquina de estados con el dibujo, el ratón y el sistema.
///
/// No hay bucle por fotograma. Duerme hasta el siguiente cambio, y si no se ve, no hace nada.
final class PetEngine: NSObject {
    /// Cada cuánto comprueba si un icono nuevo de la barra de menús le ha quitado sitio. Es lo
    /// más caro que hace la mascota, unos 10 ms, así que a partir de los 20 se junta con otro aviso.
    private static let zoneCheck: (earliest: Duration, latest: Duration) = (.seconds(20), .seconds(30))
    /// Lo que tardan los iconos en colocarse tras un cambio de escritorio.
    private static let menuBarSettling: Duration = .seconds(1)

    let stage: PetStage
    let view = PetView()

    private let log = Logger(category: "pet")
    private let panel = OverlayPanel(level: .pet)
    private let sight: (NSWindow) -> WindowSight
    private let measureGap: () -> CGFloat
    private let renderer: PetRenderer
    private let animator: PetAnimator
    private var machine: PetStateMachine
    private lazy var interaction = PetInteractionManager(view: view, pixel: stage.pixel) { [weak self] in self?.send($0) }
    private lazy var alarm = Alarm { [weak self] in self?.alarmRang() }
    private var isVisible = false
    /// El último hueco medido hasta los iconos.
    private var gap: CGFloat
    private(set) var isQuietTime = false
    /// Cuándo se para, si no vuelve a verse antes.
    private var pauseAt: ContinuousClock.Instant?
    /// Desde cuándo se pueden mirar los iconos, y cuándo hay que hacerlo.
    private var nextZoneCheck = ContinuousClock.now...ContinuousClock.now

    /// Lo que está haciendo.
    var state: PetState { machine.state }

    var isDisplayAwake: Bool {
        didSet { if isDisplayAwake != oldValue { refreshVisibility() } }
    }

    var isAnimated: Bool {
        didSet { if isAnimated != oldValue { updateMotion() } }
    }

    /// Si se ve también sobre apps a pantalla completa.
    var showsInFullScreen: Bool {
        get { panel.showsInFullScreen }
        set {
            panel.showsInFullScreen = newValue
            if isVisible { refreshVisibility() }
        }
    }

    /// - Parameters:
    ///   - isAnimated: con `false`, poses fijas, como con Reducir movimiento.
    ///   - sight: solo cambia en las pruebas, que no controlan los Spaces ni el bloqueo.
    ///   - measureGap: ídem con los iconos de la barra de menús.
    init(
        sprites: PetSprites,
        stage: PetStage,
        activity: PetActivity,
        isDisplayAwake: Bool,
        isAnimated: Bool = true,
        seed: UInt64 = .random(in: 0...(.max)),
        sight: @escaping (NSWindow) -> WindowSight = { WindowSight($0) },
        measureGap: (() -> CGFloat)? = nil
    ) {
        self.stage = stage
        self.isDisplayAwake = isDisplayAwake
        self.isAnimated = isAnimated
        self.sight = sight
        let measure = measureGap ?? { [panel] in MenuBarGap.measure(beside: stage.geometry, for: panel) }
        self.measureGap = measure
        gap = measure()

        panel.contentView = view
        panel.setFrame(stage.window, display: false)
        let renderer = CALayerPetRenderer(stage: stage, in: view.layer ?? CALayer())
        self.renderer = renderer
        animator = PetAnimator(sprites: sprites, renderer: renderer)

        var personality = PetPersonality.standard, timing = PetStateMachine.Timing()
        #if DEBUG || MEASURE
        if let state = DebugOptions.petState.flatMap(PetState.init(rawValue:)) {
            (personality, timing) = PetDemo.settings(for: state)
        }
        #endif
        machine = PetStateMachine(
            manifest: sprites.manifest, zone: stage.zone(gap: gap),
            personality: personality, activity: activity, timing: timing, seed: seed
        )
        super.init()
    }

    func start() {
        let workspace = NSWorkspace.shared.notificationCenter
        NotificationCenter.default.addObserver(
            self, selector: #selector(visibilityChanged), name: NSWindow.didChangeOcclusionStateNotification, object: panel
        )
        workspace.addObserver(
            self, selector: #selector(visibilityChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil
        )
        workspace.addObserver(
            self, selector: #selector(motionChanged),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil
        )
        updateMotion()
        panel.orderFrontRegardless()
        log.notice("escenario \("\(self.stage.window)", privacy: .public), \(self.stage.pixel, privacy: .public) pt por píxel")
        refreshVisibility()
    }

    /// Suelta la ventana y todo lo pendiente. Después de esto no se vuelve a usar.
    func stop() {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        NotificationCenter.default.removeObserver(self)
        alarm.set(nil)
        renderer.hide()
        interaction.update(for: .hidden, sprite: .zero)
        panel.orderOut(nil)
        panel.close()
    }

    func setIslandOpen(_ open: Bool) { send(.islandOpen(open)) }

    /// Si la isla va a tener las alas fuera un buen rato.
    func setQuietTime(_ quiet: Bool) {
        isQuietTime = quiet
        send(.quietTime(quiet))
        if quiet {
            send(.zoneChanged(stage.zone(gap: gap, avoidsWings: true)))
        } else {
            // Las alas siguen fuera mientras dure el aviso final: recupera el sitio en la próxima revisión.
            nextZoneCheck = (.now + Self.zoneCheck.earliest)...(.now + Self.zoneCheck.latest)
            schedule()
        }
    }

    func hear(_ cue: PetCue) {
        switch cue {
        case .quietTime(let quiet, _):
            setQuietTime(quiet)
        case .celebrate:
            send(.celebrate)
        case .startle:
            // El mismo sobresalto que con un clic. Si está descansando tras el notch, no sale.
            send(.click)
        case .music(let isPlaying):
            send(.musicPlaying(isPlaying))
        }
    }

    func setActivity(_ activity: PetActivity) { send(.activityChanged(activity)) }

    // MARK: Sistema

    @objc private func visibilityChanged(_ notification: Notification) { refreshVisibility() }

    @objc private func motionChanged(_ notification: Notification) { updateMotion() }

    /// Cubre el bloqueo de sesión, la pantalla completa y la pantalla apagada.
    private func refreshVisibility() {
        switch isDisplayAwake ? sight(panel) : .gone {
        case .clear:
            // Sigue con el sitio que conocía hasta que los iconos estén colocados.
            let settled = ContinuousClock.now + Self.menuBarSettling
            nextZoneCheck = settled...settled
            setVisible(true)
        case .arriving: setVisible(true)
        case .gone: setVisible(false)
        case .leaving:
            guard isVisible, pauseAt == nil else { return }
            pauseAt = .now + WindowSight.leavingGrace
            schedule()
        }
    }

    private func setVisible(_ visible: Bool) {
        pauseAt = nil
        guard visible != isVisible else { return schedule() }
        isVisible = visible
        log.notice("\(visible ? "a la vista" : "en pausa", privacy: .public)")
        send(.visible(visible))
    }

    private func updateMotion() {
        let still = !isAnimated || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        animator.isStill = still
        send(.canMove(!still))
    }

    // MARK: Vida

    private func alarmRang() {
        if let pauseAt, pauseAt <= .now { return setVisible(false) }
        // Antes de que decida adónde ir.
        if .now >= nextZoneCheck.lowerBound { checkZone() }
        send(.tick)
    }

    private func checkZone() {
        let now = ContinuousClock.now
        nextZoneCheck = (now + Self.zoneCheck.earliest)...(now + Self.zoneCheck.latest)
        // A mitad de un gesto los iconos no están, y parecería que no hay sitio.
        guard sight(panel) == .clear else { return }
        gap = measureGap()
        send(.zoneChanged(stage.zone(gap: gap, avoidsWings: isQuietTime)))
    }

    func send(_ event: PetStateMachine.Event) {
        let old = machine.state
        if let action = machine.handle(event, at: .now, x: renderer.x) {
            animator.show(action)
            interaction.update(for: action.state, sprite: renderer.spriteFrame)
            if action.state != old {
                log.info("\(old.rawValue, privacy: .public) → \(action.state.rawValue, privacy: .public)")
                if action.state == .hidden, let deadline = machine.deadline {
                    let wait = Int((deadline - .now) / Duration.seconds(1))
                    log.notice("descansa tras el notch \(wait, privacy: .public) s")
                }
            }
        }
        schedule()
    }

    private func schedule() {
        // Descansando tras el notch no hay sitio que vigilar: se mira justo antes de salir.
        let isAtHome = machine.state == .hidden && machine.deadline != nil
        alarm.set([pauseAt, machine.deadline, isVisible && !isAtHome ? nextZoneCheck.upperBound : nil].compactMap(\.self).min())
    }
}
