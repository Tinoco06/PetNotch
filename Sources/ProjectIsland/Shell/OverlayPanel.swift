import AppKit

/// Ventana transparente sobre la barra de menús. La isla y la mascota tienen una cada una.
///
/// No quita el foco y deja pasar los clics fuera de lo que dibuja. Para no perder esto último,
/// **no asignes `ignoresMouseEvents`**, ni siquiera a `false`.
final class OverlayPanel: NSPanel {
    /// Si se ve también sobre apps a pantalla completa.
    var showsInFullScreen = false {
        didSet { if showsInFullScreen != oldValue { applySpaces() } }
    }

    init(level: NSWindow.Level) {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        // Quien la crea la suelta: cerrarla no debe liberarla por su cuenta.
        isReleasedWhenClosed = false
        self.level = level
        applySpaces()
    }

    /// Sin `.fullScreenNone`, macOS la muestra también sobre apps a pantalla completa.
    private func applySpaces() {
        collectionBehavior = [
            .canJoinAllSpaces, .stationary, .ignoresCycle, showsInFullScreen ? .fullScreenAuxiliary : .fullScreenNone,
        ]
    }

    // AppKit la consulta en cada cambio de marco. La posición la decide NotchGeometry.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

extension NSWindow.Level {
    /// La mascota va debajo para que la isla abierta la tape. Más arriba taparían alertas del sistema.
    static let island = NSWindow.Level.statusBar + 1
    static let pet = NSWindow.Level.statusBar
}
