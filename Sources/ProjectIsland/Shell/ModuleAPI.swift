import IslandCore
import SwiftUI

/// Una función de la isla: batería, temporizador, música…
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
    /// Cuenta a la mascota lo que pasa. Qué hace con ello lo decide ella.
    var tellPet: (PetCue) -> Void = { _ in }
}

/// Lo que un módulo puede contarle a la mascota.
enum PetCue: Equatable {
    /// Empieza o termina un rato largo con las alas a la vista. Se aparta de ellas y duerme.
    case quietTime(Bool)
    /// Algo que esperaba el usuario ha terminado.
    case celebrate
    /// Algo pide atención.
    case startle
}

/// Los módulos sin avisos solo tienen tarjeta en el panel.
extension IslandModule {
    func compactView(for activity: Activity) -> CompactView { CompactView { EmptyView() } trailing: { EmptyView() } }
    var glance: AnyView? { nil }
}

/// Un icono a la izquierda del notch y un dato a la derecha, o una línea por debajo si no cabe ahí.
struct CompactView {
    enum Shape {
        case wings(leading: AnyView, trailing: AnyView)
        case line(AnyView)
    }

    let shape: Shape
    /// Color del contorno, para lo que debe llamar la atención. Sin él, no lleva.
    var tint: Color?
    var isLine: Bool { if case .line = shape { true } else { false } }

    init(@ViewBuilder leading: () -> some View, @ViewBuilder trailing: () -> some View) {
        shape = .wings(leading: AnyView(leading()), trailing: AnyView(trailing()))
    }

    init(tint: Color? = nil, @ViewBuilder line: () -> some View) {
        self.tint = tint
        shape = .line(AnyView(line()))
    }
}

/// Motivo por el que un módulo no puede funcionar en este Mac, en palabras para el usuario.
struct ModuleError: LocalizedError {
    let errorDescription: String?
    init(_ description: String) { errorDescription = description }
}
