import AppKit
import IslandCore

/// Hueco libre en la barra de menús a la derecha del notch.
///
/// Mídelo justo antes de usarlo: los iconos se deslizan durante casi un segundo cuando
/// aparece o desaparece uno.
///
/// Lee la posición de las ventanas del sistema, que no exige permisos. Apple no garantiza
/// que los iconos sigan apareciendo ahí, y desde macOS 27 no aparecen: la barra es una sola ventana.
/// Si no se ven, el hueco es 0.
enum MenuBarGap {
    /// Lo que se ocupa sin saber qué hay, junto a un notch dibujado: 50 pt y 8 de aire, lo mismo que la
    /// mascota por la izquierda. En el centro de la pantalla es raro que haya iconos.
    static let blind: CGFloat = 58

    /// - Parameter panel: la ventana que lo va a ocupar. A pantalla completa macOS retira todos los
    ///   iconos, así que si puede estar ahí, que no haya ninguno es que está libre.
    /// - Parameter usesHiddenBar: si puede ocupar el sitio de una barra de menús que se oculta sola.
    ///   Es para lo que dura un momento: la barra puede volver en cualquier instante.
    static func measure(beside geometry: NotchGeometry, for panel: OverlayPanel, usesHiddenBar: Bool = false) -> CGFloat {
        let windows = windowsOnScreen()
        // Sin ninguna ventana es que no se han podido leer.
        let isBarHidden = !windows.isEmpty && !geometry.hasMenuBar(windows.filter { $0.level == .mainMenu }.map(\.frame))
        let isFree = panel.showsInFullScreen || (usesHiddenBar && isBarHidden)
        return geometry.trailingGap(
            before: windows.filter { $0.level == .statusBar }.map(\.frame),
            whenEmpty: isFree ? .infinity : geometry.isDrawn ? blind : 0
        )
    }

    /// Las de las demás apps y del sistema.
    private static func windowsOnScreen() -> [(level: NSWindow.Level, frame: CGRect)] {
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[CFString: Any]]
        // Estas posiciones miden desde arriba de la pantalla principal; AppKit, desde abajo.
        let mainHeight = CGDisplayBounds(CGMainDisplayID()).height

        return (windows ?? []).compactMap { window in
            guard let layer = window[kCGWindowLayer] as? Int,
                  window[kCGWindowAlpha] as? Double != 0,
                  window[kCGWindowOwnerPID] as? pid_t != getpid(),
                  let bounds = window[kCGWindowBounds] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds)
            else { return nil }
            return (
                NSWindow.Level(layer),
                CGRect(x: frame.minX, y: mainHeight - frame.maxY, width: frame.width, height: frame.height)
            )
        }
    }
}
