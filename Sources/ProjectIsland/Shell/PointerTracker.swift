import AppKit

/// Avisa de cuándo entra y sale el cursor de una zona de la ventana.
///
/// El hover de SwiftUI no sirve aquí: en una ventana en parte transparente sigue activo cuando
/// el cursor ya está sobre lo transparente. Un área propia funciona incluso si no hay nada
/// dibujado, no captura clics y no despierta la app mientras el cursor está en otro sitio.
final class PointerTracker: NSResponder {
    private weak var view: NSView?
    private var area: NSTrackingArea?
    private let onChange: (Bool) -> Void

    init(view: NSView, onChange: @escaping (Bool) -> Void) {
        self.view = view
        self.onChange = onChange
        super.init()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Se crea por código") }

    /// En coordenadas de la vista. `nil` deja de vigilar.
    var region: CGRect? {
        didSet {
            guard region != oldValue else { return }
            if let area { view?.removeTrackingArea(area) }
            area = region.map { NSTrackingArea(rect: $0, options: [.mouseEnteredAndExited, .activeAlways], owner: self) }
            if let area { view?.addTrackingArea(area) }
        }
    }

    /// Dónde está el cursor ahora, si está en la zona. AppKit no avisa si es la zona la que se mueve.
    var pointer: CGPoint? {
        guard let region, let view, let window = view.window else { return nil }
        let point = view.convert(window.convertPoint(fromScreen: NSEvent.mouseLocation), from: nil)
        return region.contains(point) ? point : nil
    }

    override func mouseEntered(with event: NSEvent) { onChange(true) }
    override func mouseExited(with event: NSEvent) { onChange(false) }
}
