import AppKit

/// Si una ventana se puede ver, según macOS.
///
/// Al deslizar entre escritorios los dos avisos no llegan juntos: la ventana deja de contar como
/// visible al empezar el gesto, y el escritorio cambia unos 0,4 s después, al terminar. Al volver
/// es al revés.
enum WindowSight {
    case clear
    /// Ya se ve, pero el gesto no ha terminado: la barra de menús puede no tener iconos todavía.
    case arriving
    /// Empieza un cambio de escritorio, que se puede cancelar, o se ha bloqueado la sesión.
    case leaving
    case gone

    /// Cuánto se espera en `leaving` antes de darla por oculta. Sin esperar, parpadearía en cada gesto.
    static let leavingGrace: Duration = .seconds(2)

    init(_ window: NSWindow) {
        self = switch (window.occlusionState.contains(.visible), window.isOnActiveSpace) {
        case (true, true): .clear
        case (true, false): .arriving
        case (false, true): .leaving
        case (false, false): .gone
        }
    }
}
