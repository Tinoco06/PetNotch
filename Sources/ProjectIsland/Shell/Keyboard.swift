import AppKit

/// Presta el teclado a una ventana de la app y se lo devuelve a quien lo tuviera.
///
/// Comprobado en este equipo: la otra app sigue delante todo el tiempo, y la isla no parpadea.
struct Keyboard {
    var take: (OverlayPanel) -> Void
    var giveBack: (OverlayPanel) -> Void

    static let system = Keyboard(
        take: { panel in
            panel.acceptsKeyboard = true
            panel.makeKey()
        },
        giveBack: { panel in
            panel.acceptsKeyboard = false
            guard panel.isKeyWindow else { return }
            // macOS lo devuelve al retirar la ventana que lo tiene. Para no retirar la isla, que
            // parpadearía, lo toma un instante otra que no se ve.
            let decoy = OverlayPanel(level: .pet)
            decoy.setFrame(CGRect(x: -30_000, y: 0, width: 40, height: 40), display: false)
            decoy.acceptsKeyboard = true
            decoy.makeKeyAndOrderFront(nil)
            decoy.orderOut(nil)
            decoy.close()
        }
    )
}
