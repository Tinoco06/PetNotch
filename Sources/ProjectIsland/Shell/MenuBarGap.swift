import AppKit
import IslandCore

/// Hueco libre en la barra de menús a la derecha del notch.
///
/// Mídelo justo antes de usarlo: los iconos se deslizan durante casi un segundo cuando
/// aparece o desaparece uno.
///
/// Lee la posición de las ventanas del sistema, que no exige permisos. Apple no garantiza
/// que los iconos sigan apareciendo ahí: si dejan de verse, el hueco es 0.
enum MenuBarGap {
    /// - Parameter panel: la ventana que lo va a ocupar. A pantalla completa macOS retira todos los
    ///   iconos, así que si puede estar ahí, que no haya ninguno es que está libre.
    static func measure(beside geometry: NotchGeometry, for panel: OverlayPanel) -> CGFloat {
        geometry.trailingGap(before: menuBarItems(), whenEmpty: panel.showsInFullScreen ? .infinity : 0)
    }

    private static func menuBarItems() -> [CGRect] {
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[CFString: Any]]
        // Estas posiciones miden desde arriba de la pantalla principal; AppKit, desde abajo.
        let mainHeight = CGDisplayBounds(CGMainDisplayID()).height

        return (windows ?? []).compactMap { window in
            guard window[kCGWindowLayer] as? Int == NSWindow.Level.statusBar.rawValue,
                  window[kCGWindowOwnerPID] as? pid_t != getpid(),
                  let bounds = window[kCGWindowBounds] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds)
            else { return nil }
            return CGRect(x: frame.minX, y: mainHeight - frame.maxY, width: frame.width, height: frame.height)
        }
    }
}
