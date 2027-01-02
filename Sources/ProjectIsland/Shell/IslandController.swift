import AppKit
import IslandCore
import os
import SwiftUI

/// Une la lógica de `IslandState` con la ventana: traduce lo que pasa en eventos, dibuja la fase
/// resultante y programa el siguiente aviso.
final class IslandController: NSObject {
    /// De dónde sale lo que se enseña. Lo pone `AppDelegate`.
    var modules: ModuleRegistry?
    /// Avisa cuando el usuario abre o cierra la isla.
    var onOpenChange: (Bool) -> Void = { _ in }
    var openSettings: () -> Void = {}

    let model = IslandModel()

    private let log = Logger(category: "island")
    let panel = OverlayPanel(level: .island)
    private let sight: (NSWindow) -> WindowSight
    private let keyboard: Keyboard
    private let content: IslandHostingView
    private lazy var pointer = PointerTracker(view: content) { [weak self] in self?.pointerMoved(inside: $0) }

    private var state = IslandState()
    private var focusMode = FocusMode()
    private let light = EdgeLight()
    /// A quién avisar cuando el teclado se vaya sin que lo haya devuelto.
    private var keyboardLost: (() -> Void)?
    /// La última página que se vio. Vuelve a abrirse por ella.
    private var page = PanelPage.now
    private var geometry: NotchGeometry?
    private var isDisplayAwake = true
    /// `false` a pantalla completa y con la sesión bloqueada.
    private var isInSight = true
    /// Cuándo se oculta, si no vuelve a verse antes.
    private var hideAt: ContinuousClock.Instant?
    private var trailingGap: CGFloat = 0
    /// En reposo no hay ningún aviso pendiente.
    private lazy var alarm = Alarm { [weak self] in self?.alarmRang() }

    /// Con `false` no tiene ventana en pantalla.
    var isEnabled = true {
        didSet {
            guard isEnabled != oldValue else { return }
            // Lo que se supiera era de cuando no tenía ventana.
            isInSight = true
            hideAt = nil
            update(geometry, isDisplayAwake: isDisplayAwake)
        }
    }

    /// Si se ve también sobre apps a pantalla completa.
    var showsInFullScreen = false {
        didSet {
            panel.showsInFullScreen = showsInFullScreen || isSummoned
            refreshAvailability()
        }
    }
    /// Se ha llamado con un atajo sobre una app a pantalla completa, y qué hacer cuando se vea.
    private var isSummoned = false
    private var summoned: (() -> Void)?
    private lazy var summonAlarm = Alarm { [weak self] in
        if self?.state.phase.isOpen == false { self?.endSummon() }
    }

    /// Con `false` no hace caso del cursor real. Lo usan la demo y las pruebas.
    var followsPointer = true

    /// - Parameters:
    ///   - sight: solo cambia en las pruebas, que no controlan los Spaces ni el bloqueo.
    ///   - keyboard: ídem. Las pruebas no se lo quitan a quien esté escribiendo.
    init(sight: @escaping (NSWindow) -> WindowSight = { WindowSight($0) }, keyboard: Keyboard = .system) {
        self.sight = sight
        self.keyboard = keyboard
        content = IslandHostingView(rootView: IslandView(model: model))
        super.init()
        // El tamaño y la posición los decide NotchGeometry, no SwiftUI.
        content.sizingOptions = []
        content.safeAreaRegions = []
        panel.contentView = content
        model.onClick = { [weak self] in self?.send(.click) }
        model.onOpen = { [weak self] in self?.send(.open) }
        model.onDismiss = { [weak self] in self?.send(.dismiss) }
        model.onPage = { [weak self] in
            // Quien estuviera escribiendo se ha ido a otra tarjeta.
            self?.keyboardLeft()
            self?.turn(to: $0)
        }
        model.onFocusMode = { [weak self] in self?.changeFocusMode { $0.toggle() } }
        model.onSettings = { [weak self] in
            self?.send(.dismiss)
            self?.openSettings()
        }

        panel.onEscape = { [weak self] in self?.send(.dismiss) }
        panel.onKey = { [weak self] in self?.pressed($0) }

        // A pantalla completa la ventana no está en el Space activo. Con la sesión bloqueada sí, pero
        // deja de contar como visible.
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(sightChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(sightChanged), name: NSWindow.didChangeOcclusionStateNotification, object: panel
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(keyboardLeft), name: NSWindow.didResignKeyNotification, object: panel
        )
    }

    // MARK: Entradas

    func update(_ geometry: NotchGeometry?, isDisplayAwake: Bool) {
        self.geometry = geometry
        self.isDisplayAwake = isDisplayAwake
        if let geometry, isEnabled {
            let frame = geometry.panelFrame(size: DesignTokens.panelSize)
            panel.setFrame(frame, display: true)
            panel.orderFrontRegardless()
            model.notch = geometry.notchFrame(in: frame)
            log.notice("ventana en \("\(frame)", privacy: .public)")
        } else {
            panel.orderOut(nil)
        }
        refreshAvailability()
        // La fase puede ser la misma en otro sitio.
        render(animation: nil)
        checkPointer()
    }

    func post(_ activity: Activity) { send(.post(activity)) }
    func end(_ id: Activity.ID) { send(.end(id)) }
    func endAll(module: String) { send(.endAll(module: module)) }

    func holdFocusMode(_ isNeeded: Bool) { changeFocusMode { $0.hold(isNeeded) } }

    /// Desde el teclado no hay otra forma de saber cómo ha quedado: lo dice la propia isla.
    func toggleFocusMode() {
        changeFocusMode { $0.toggle() }
        send(.post(Activity(id: "island.focus", module: Self.id, priority: .critical, duration: .seconds(2))))
    }

    private func changeFocusMode(_ change: (inout FocusMode) -> Void) {
        change(&focusMode)
        guard focusMode.isOn != model.isFocusMode else { return }
        withAnimation(DesignTokens.Motion.reduced) { model.isFocusMode = focusMode.isOn }
        log.notice("modo concentración: \(self.focusMode.isOn)")
        send(.focusMode(focusMode.isOn))
    }

    /// Lanza una luz por el borde de la pantalla. Avisa al llegar al notch o, si no se va a ver o
    /// distraería, en el momento.
    func shine(_ color: NSColor, arrived: @escaping () -> Void) {
        guard let geometry, state.phase != .hidden, !focusMode.isOn,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        else { return arrived() }
        light.run(color, to: geometry, showsInFullScreen: showsInFullScreen, arrived: arrived)
    }

    // MARK: Teclado

    /// Alguien quiere escribir en el panel. Quien lo tuviera antes lo pierde.
    func takeKeyboard(lost: @escaping () -> Void) {
        guard state.phase.isOpen else { return lost() }
        keyboardLost?()
        keyboardLost = lost
        keyboard.take(panel)
        send(.hold(true))
    }

    func giveBackKeyboard() {
        guard panel.acceptsKeyboard else { return }
        keyboardLost = nil
        keyboard.giveBack(panel)
        send(.hold(false))
    }

    /// Lo tiene otra ventana, o la isla se ha cerrado.
    @objc private func keyboardLeft() {
        guard panel.acceptsKeyboard else { return }
        let lost = keyboardLost
        giveBackKeyboard()
        lost?()
    }

    /// El atajo de abrir el panel lo cierra si ya lo está.
    func toggleFromKeyboard() {
        if state.phase == .expanded { send(.dismiss) } else { openFromKeyboard(on: nil) {} }
    }

    /// Abre el panel sin cursor, también sobre una app a pantalla completa: si se ha pulsado un atajo, se
    /// quiere ver. Tiene el teclado, así que las flechas y Escape funcionan.
    /// - Parameter page: `nil` para dejar la que toque.
    func openFromKeyboard(on page: PanelPage?, then opened: @escaping () -> Void) {
        guard state.phase != .hidden else { return summon { [weak self] in self?.openFromKeyboard(on: page, then: opened) } }
        send(.open)
        if let page, model.pages.contains(page) { turn(to: page) }
        takeKeyboard {}
        opened()
    }

    /// Enseña la isla sobre una app a pantalla completa, aunque en Ajustes esté apagado, hasta que se cierre.
    private func summon(then seen: @escaping () -> Void) {
        guard isEnabled, geometry != nil, isDisplayAwake, !isSummoned else { return }
        isSummoned = true
        summoned = seen
        panel.showsInFullScreen = true
        refreshAvailability()
        // Con la sesión bloqueada no se vería de ninguna forma: no lo deja pendiente para después.
        summonAlarm.set(.now + .seconds(1))
    }

    private func endSummon() {
        guard isSummoned else { return }
        summonAlarm.set(nil)
        (isSummoned, summoned) = (false, nil)
        panel.showsInFullScreen = showsInFullScreen
        refreshAvailability()
    }

    /// Con el panel abierto desde el teclado, las flechas cambian de página.
    private func pressed(_ event: NSEvent) {
        guard state.phase == .expanded, let index = model.pages.firstIndex(of: page) else { return }
        let step = switch event.specialKey {
        case .leftArrow: -1
        case .rightArrow: 1
        default: 0
        }
        if step != 0, model.pages.indices.contains(index + step) { turn(to: model.pages[index + step]) }
    }

    // MARK: Páginas

    private func turn(to page: PanelPage) {
        guard page != self.page else { return }
        self.page = page
        render(animation: animation(from: .peek, to: .peek))
        checkPointer()
    }

    @objc private func sightChanged(_ notification: Notification) {
        refreshAvailability()
    }

    private func refreshAvailability() {
        switch sight(panel) {
        case .clear:
            isInSight = true
            hideAt = nil
        case .arriving, .gone:
            isInSight = false
            hideAt = nil
        case .leaving:
            if isInSight, isEnabled, hideAt == nil { hideAt = .now + WindowSight.leavingGrace }
        }
        sendAvailability()
    }

    private func sendAvailability() {
        send(.available(isEnabled && geometry != nil && isDisplayAwake && isInSight))
    }

    private func alarmRang() {
        guard let hideAt, hideAt <= .now else { return send(.tick) }
        self.hideAt = nil
        isInSight = false
        sendAvailability()
    }

    func send(_ event: IslandState.Event) {
        let old = (phase: state.phase, activity: state.activity)
        state.handle(event, at: .now)
        alarm.set([hideAt, state.deadline].compactMap(\.self).min())
        guard state.phase != old.phase || state.activity != old.activity else { return }
        // Un clic en algo que está pasando lleva a su página.
        if state.phase == .expanded, old.phase != .expanded, let activity = state.activity {
            page = modules?.page(of: activity.module) ?? page
        }

        render(animation: animation(from: old.phase, to: state.phase))
        if state.phase != old.phase {
            log.notice("fase \("\(old.phase) → \(self.state.phase)", privacy: .public)")
            if state.phase.isOpen != old.phase.isOpen { onOpenChange(state.phase.isOpen) }
            // Cerrada, nadie puede escribir en ella.
            if !state.phase.isOpen { keyboardLeft() }
            if old.phase == .hidden, let seen = summoned {
                summoned = nil
                seen()
            } else if isSummoned, old.phase.isOpen, !state.phase.isOpen {
                // Cuando haya terminado de cerrarse: antes desaparecería de golpe.
                summonAlarm.set(.now + .milliseconds(500))
            }
        }
        checkPointer()
    }

    /// La zona ha podido cambiar bajo un cursor quieto. Es un evento más: si mientras tanto ha
    /// caducado algo, también se dibuja.
    private func checkPointer() {
        if followsPointer { pointerMoved(inside: pointer.pointer != nil) }
    }

    /// Sin nada que contar, como en un Mac sin batería, el vistazo sería un recuadro vacío: no se abre. El
    /// panel, con un clic, sí.
    func pointerMoved(inside: Bool) {
        if inside, !state.phase.isOpen, modules?.glances.isEmpty == true { return }
        send(.pointer(inside: inside))
    }

    // MARK: Dibujo

    private func render(animation: Animation?) {
        let phase = state.phase
        let compact = state.activity.flatMap { $0.module == Self.id ? focusModeView : modules?.compactView(for: $0) }
        // Se mide al abrir y no antes: los iconos se deslizan durante casi un segundo.
        if let geometry, !model.phase.isOpen, phase == .compact || phase.isOpen {
            trailingGap = MenuBarGap.measure(beside: geometry, for: panel, usesHiddenBar: true)
        }
        let isLine = compact?.isLine ?? false
        let wings = compact == nil || isLine
            ? IslandWings.none
            : IslandWings(leading: DesignTokens.leadingWing, trailing: DesignTokens.trailingWing)
        let content = content(for: phase, compact: compact)
        var metrics = DesignTokens.island(at: geometry)
        if case .expanded(let cards) = content, !cards.isEmpty {
            metrics.expandedSize.height = DesignTokens.expandedHeight(rows: cards.rows)
        }
        let layout = IslandLayout(
            phase: phase, notch: model.notch, wings: wings, hasLine: isLine, trailingGap: trailingGap, metrics: metrics
        )

        withAnimation(animation) {
            model.phase = phase
            model.layout = layout
            model.content = content
            model.pages = modules?.pages ?? []
            model.page = page
        }

        pointer.region = followsPointer && phase != .hidden ? layout.pointerRegion : nil
    }

    /// Lo que publica la propia isla, y no un módulo.
    private static let id = "island"

    private var focusModeView: CompactView {
        let isOn = focusMode.isOn
        let moon = isOn ? "moon.fill" : "moon"
        return CompactView(tint: isOn ? .indigo : nil) {
            Image(systemName: moon).foregroundStyle(.indigo).accessibilityLabel("Focus mode")
        } trailing: {
            Text(isOn ? "On" : "Off").lineLimit(1).fixedSize()
        }
    }

    private func content(for phase: IslandState.Phase, compact: CompactView?) -> IslandModel.Content {
        switch phase {
        case .hidden, .idle:
            return .empty
        case .compact:
            guard let compact, let id = state.activity?.id else { return .empty }
            return .compact(id: id, compact)
        case .peek:
            // Lo que iba en la línea lo sustituye el vistazo, en el mismo sitio.
            return .peek(modules?.glances ?? [], compact: compact.flatMap { $0.isLine ? nil : $0 })
        case .expanded:
            // La página puede haberse quedado sin tarjetas desde la última vez.
            if let pages = modules?.pages, !pages.contains(page) { page = pages.first ?? .now }
            return .expanded(modules?.panels(on: page) ?? [])
        }
    }

    private func animation(from old: IslandState.Phase, to new: IslandState.Phase) -> Animation? {
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return DesignTokens.Motion.reduced }
        return switch new {
        case .hidden: nil
        case .expanded: DesignTokens.Motion.expand
        case .peek: DesignTokens.Motion.peek
        case .compact where !old.isOpen: DesignTokens.Motion.showCompact
        case .compact, .idle: DesignTokens.Motion.collapse
        }
    }
}

/// Responde al primer clic aunque la app no esté activa, que es siempre.
final class IslandHostingView: NSHostingView<IslandView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
