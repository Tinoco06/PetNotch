import AppKit
import PetCore

/// Traduce el ratón en gestos. Solo se entera de lo que pasa cerca de la mascota, y solo mientras
/// ella puede reaccionar: no hay monitores globales.
///
/// macOS avisa cuando el cursor entra y sale de la zona. Dentro, se mira dónde está cada poco:
/// los avisos de movimiento llegarían hasta 60 veces por segundo, y sobre lo transparente no hay
/// garantía de que lleguen.
final class PetInteractionManager {
    typealias Instant = ContinuousClock.Instant

    /// Cada cuánto se mira, con el cursor en movimiento y con el cursor parado.
    private static let interval: Duration = .milliseconds(200)
    private static let calmInterval: Duration = .seconds(1)
    /// Cuánto hay que mover el cursor encima para que cuente como caricia.
    private static let caressTime: Duration = .milliseconds(600)
    /// Un hueco mayor que este entre movimientos corta la caricia: el cursor está quieto.
    private static let pause: Duration = .milliseconds(500)

    private let view: PetView
    private let pixel: CGFloat
    private let send: (PetStateMachine.Event) -> Void
    private let locate: (PointerTracker) -> CGPoint?
    private lazy var tracker = PointerTracker(view: view) { [weak self] in $0 ? self?.look() : self?.forget() }
    private lazy var clock = Alarm { [weak self] in self?.look() }

    private var sprite = CGRect.zero
    private var isWatching = false
    private var last: (point: CGPoint, time: Instant)?
    private var overSince: Instant?

    /// - Parameter locate: dónde está el cursor. Solo cambia en las pruebas.
    init(
        view: PetView, pixel: CGFloat, locate: @escaping (PointerTracker) -> CGPoint? = { $0.pointer },
        send: @escaping (PetStateMachine.Event) -> Void
    ) {
        self.view = view
        self.pixel = pixel
        self.locate = locate
        self.send = send
        view.onClick = { [weak self] in self?.clicked(count: $0) }
    }

    /// Qué vigilar según lo que esté haciendo.
    func update(for state: PetState, sprite: CGRect) {
        self.sprite = sprite
        isWatching = state == .idle || state == .play
        tracker.region = switch state {
        // Despierta y quieta se fija en lo que hay alrededor.
        case .idle, .play:
            sprite.insetBy(dx: -PetStage.Limits.reach, dy: -PetStage.Limits.reach).intersection(view.bounds)
        // Se la puede acariciar sin despertarla antes de tiempo.
        case .sleep, .react, .dance: sprite
        // De paso solo atiende a los clics.
        case .walk, .run, .hidden, .dragged: nil
        }
        // La zona ha podido aparecer o moverse bajo un cursor quieto.
        clock.set(locate(tracker) == nil ? nil : .now + Self.interval)
    }

    func clicked(count: Int) {
        // Del tercer clic en adelante no se hace nada.
        if count == 1 { send(.click) } else if count == 2 { send(.doubleClick) }
    }

    /// El cursor anda cerca: apunta dónde está y vuelve a mirar en un rato.
    private func look() {
        guard let point = locate(tracker) else { return forget() }
        let now = Instant.now
        if point != last?.point { pointerMoved(to: point, at: now) }
        let isCalm = last.map { now - $0.time > Self.pause } ?? true
        clock.set(now + (isCalm ? Self.calmInterval : Self.interval), tolerance: .milliseconds(50))
    }

    private func forget() {
        clock.set(nil)
        overSince = nil
    }

    func pointerMoved(to point: CGPoint, at now: Instant) {
        let isContinuous = last.map { now - $0.time <= Self.pause } ?? false
        last = (point, now)

        guard sprite.contains(point) else {
            overSince = nil
            if isWatching { send(.pointerMoved(offset: Int(((point.x - sprite.midX) / pixel).rounded()))) }
            return
        }
        guard let start = overSince, isContinuous else { return overSince = now }
        if now - start >= Self.caressTime {
            overSince = nil
            send(.caress)
        }
    }
}

/// Lo que recibe los clics. Las capas las pone el renderizador.
final class PetView: NSView {
    var onClick: (Int) -> Void = { _ in }
    var makeMenu: () -> NSMenu? = { nil }

    override init(frame: NSRect) {
        super.init(frame: frame)
        layer = CALayer()
        wantsLayer = true
        // Es un adorno: VoiceOver no la anuncia.
        setAccessibilityElement(false)
        setAccessibilityHidden(true)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Se crea por código") }

    /// La app nunca está activa, así que todos los clics son "el primero".
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { onClick(event.clickCount) }
    override func menu(for event: NSEvent) -> NSMenu? { makeMenu() }
}
