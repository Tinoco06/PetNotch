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

    let model = IslandModel()

    private let log = Logger(category: "island")
    private let panel = OverlayPanel(level: .island)
    private let isOnActiveSpace: (NSWindow) -> Bool
    private let content: IslandHostingView
    private lazy var pointer = PointerTracker(view: content) { [weak self] in self?.send(.pointer(inside: $0)) }

    private var state = IslandState()
    private var geometry: NotchGeometry?
    private var isDisplayAwake = true
    private var trailingGap: CGFloat = 0
    /// En reposo no hay ningún aviso pendiente.
    private lazy var alarm = Alarm { [weak self] in self?.send(.tick) }

    /// Con `false` no tiene ventana en pantalla.
    var isEnabled = true {
        didSet { if isEnabled != oldValue { update(geometry, isDisplayAwake: isDisplayAwake) } }
    }

    /// Si se ve también sobre apps a pantalla completa.
    var showsInFullScreen: Bool {
        get { panel.showsInFullScreen }
        set {
            panel.showsInFullScreen = newValue
            refreshAvailability()
        }
    }

    /// Con `false` no hace caso del cursor real. Lo usan la demo y las pruebas.
    var followsPointer = true

    /// - Parameter isOnActiveSpace: solo cambia en las pruebas, que no controlan los Spaces.
    init(isOnActiveSpace: @escaping (NSWindow) -> Bool = { $0.isOnActiveSpace }) {
        self.isOnActiveSpace = isOnActiveSpace
        content = IslandHostingView(rootView: IslandView(model: model))
        super.init()
        // El tamaño y la posición los decide NotchGeometry, no SwiftUI.
        content.sizingOptions = []
        content.safeAreaRegions = []
        panel.contentView = content
        model.onClick = { [weak self] in self?.send(.click) }
        model.onOpen = { [weak self] in self?.send(.open) }
        model.onDismiss = { [weak self] in self?.send(.dismiss) }

        // A pantalla completa la ventana no está en el Space activo.
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(activeSpaceChanged),
            name: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil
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

    @objc private func activeSpaceChanged(_ notification: Notification) {
        refreshAvailability()
    }

    private func refreshAvailability() {
        send(.available(isEnabled && geometry != nil && isDisplayAwake && isOnActiveSpace(panel)))
    }

    func send(_ event: IslandState.Event) {
        let old = (phase: state.phase, activity: state.activity)
        state.handle(event, at: .now)
        alarm.set(state.deadline)
        guard state.phase != old.phase || state.activity != old.activity else { return }

        render(animation: animation(from: old.phase, to: state.phase))
        if state.phase != old.phase {
            log.notice("fase \("\(old.phase) → \(self.state.phase)", privacy: .public)")
            if state.phase.isOpen != old.phase.isOpen { onOpenChange(state.phase.isOpen) }
        }
        checkPointer()
    }

    /// La zona ha podido cambiar bajo un cursor quieto. Es un evento más: si mientras tanto ha
    /// caducado algo, también se dibuja.
    private func checkPointer() {
        if followsPointer { send(.pointer(inside: pointer.pointer != nil)) }
    }

    // MARK: Dibujo

    private func render(animation: Animation?) {
        let phase = state.phase
        let compact = state.activity.flatMap { modules?.compactView(for: $0) }
        // Se mide al abrir y no antes: los iconos se deslizan durante casi un segundo.
        if let geometry, !model.phase.isOpen, phase == .compact || phase.isOpen {
            trailingGap = MenuBarGap.measure(beside: geometry, for: panel)
        }
        let wings = compact == nil
            ? IslandWings.none
            : IslandWings(leading: DesignTokens.leadingWing, trailing: DesignTokens.trailingWing)
        let layout = IslandLayout(
            phase: phase, notch: model.notch, wings: wings, trailingGap: trailingGap, metrics: DesignTokens.island
        )

        withAnimation(animation) {
            model.phase = phase
            model.layout = layout
            model.content = content(for: phase, compact: compact)
        }

        pointer.region = followsPointer && phase != .hidden ? layout.pointerRegion : nil
    }

    private func content(for phase: IslandState.Phase, compact: CompactView?) -> IslandModel.Content {
        switch phase {
        case .hidden, .idle:
            return .empty
        case .compact:
            guard let compact, let id = state.activity?.id else { return .empty }
            return .compact(id: id, compact)
        case .peek:
            return .peek(modules?.glances ?? [], compact: compact)
        case .expanded:
            return .expanded(modules?.panels ?? [])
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
