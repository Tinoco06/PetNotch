import IslandCore
import SwiftUI

/// Una función de la isla: volumen, batería, música…
///
/// Para añadir una basta una carpeta en Modules/ y una línea en `ModuleRegistry.available`. Los
/// módulos no se importan entre sí ni conocen la ventana.
protocol IslandModule: AnyObject {
    static var descriptor: ModuleDescriptor { get }

    init(context: ModuleContext)

    /// Empieza a escuchar. Si lanza un error, el registro desactiva el módulo.
    func start() throws
    /// Deja de escuchar y suelta todo lo que haya creado.
    func stop()

    /// Cómo se ve una actividad suya en las alas del notch.
    func compactView(for activity: Activity) -> CompactView
    /// Dato breve para el vistazo. `nil` si no hay nada que contar.
    var glance: AnyView? { get }
    /// Su tarjeta en el panel abierto. `nil` si no tiene.
    var panel: AnyView? { get }
}

struct ModuleDescriptor {
    let id: String
    let name: String
    var isEnabledByDefault = true
}

/// Lo que un módulo puede hacer fuera de su carpeta.
struct ModuleContext {
    let post: (Activity) -> Void
    let end: (Activity.ID) -> Void
}

/// Un icono a la izquierda del notch y un dato a la derecha.
struct CompactView {
    let leading: AnyView
    let trailing: AnyView

    init(@ViewBuilder leading: () -> some View, @ViewBuilder trailing: () -> some View) {
        self.leading = AnyView(leading())
        self.trailing = AnyView(trailing())
    }
}

/// Motivo por el que un módulo no puede funcionar en este Mac, en palabras para el usuario.
struct ModuleError: LocalizedError {
    let errorDescription: String?
    init(_ description: String) { errorDescription = description }
}
