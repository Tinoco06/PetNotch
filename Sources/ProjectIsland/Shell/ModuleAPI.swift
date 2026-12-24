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
    /// Sus opciones en Ajustes. `nil` si no tiene.
    var options: AnyView? { get }
}

struct ModuleDescriptor {
    let id: String
    let name: String
    /// Lo que conviene saber antes de encenderlo. Sale debajo de su interruptor.
    var note: String?
    var isEnabledByDefault = true
    /// Dónde va su tarjeta en el panel abierto, y cuántas filas ocupa.
    var page = PanelPage.now
    var rows = 1
}

/// Lo que un módulo puede hacer fuera de su carpeta.
struct ModuleContext {
    let post: (Activity) -> Void
    let end: (Activity.ID) -> Void
    /// Cuenta a la mascota lo que pasa. Qué hace con ello lo decide ella.
    var tellPet: (PetCue) -> Void = { _ in }
    /// Lanza una luz desde la esquina de la pantalla y avisa cuando llega al notch. Si ahora no se
    /// puede ver, avisa en el momento.
    var shine: (NSColor, _ arrived: @escaping () -> Void) -> Void = { _, arrived in arrived() }
    /// Pide el modo concentración mientras lo necesite. Lo que haga el usuario manda.
    var holdFocusMode: (Bool) -> Void = { _ in }
    /// Cierra el panel, si el usuario lo tiene abierto.
    var closePanel: () -> Void = {}
    var keyboard = KeyboardAccess()
    var storage = ModuleStorage()
}

/// Para que el usuario escriba en la tarjeta de un módulo.
struct KeyboardAccess {
    /// Lo pide tras un clic del usuario, nunca por su cuenta. La isla no se cierra mientras tanto.
    /// `lost`: el usuario se ha ido a otra ventana o ha cerrado la isla.
    var take: (_ lost: @escaping () -> Void) -> Void = { _ in }
    /// Ha terminado de escribir.
    var giveBack: () -> Void = {}
}

/// Lo que un módulo recuerda al cerrar la app. Se queda en este Mac.
struct ModuleStorage {
    var load: (_ key: String) -> Data? = { _ in nil }
    var save: (_ key: String, Data) -> Void = { _, _ in }

    func value<Value: Decodable>(_ type: Value.Type, for key: String) -> Value? {
        load(key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    func save(_ value: some Encodable, for key: String) {
        if let data = try? JSONEncoder().encode(value) { save(key, data) }
    }
}

/// Lo que un módulo puede contarle a la mascota.
enum PetCue: Equatable {
    /// Un módulo empieza o termina un rato largo con las alas a la vista. Se aparta de ellas y duerme.
    case quietTime(Bool, by: String)
    /// Algo que esperaba el usuario ha terminado.
    case celebrate
    /// Algo pide atención.
    case startle
    /// Empieza una canción, o se para la música.
    case music(Bool)
}

/// Los módulos sin avisos solo tienen tarjeta en el panel.
extension IslandModule {
    func compactView(for activity: Activity) -> CompactView { CompactView { EmptyView() } trailing: { EmptyView() } }
    var glance: AnyView? { nil }
    var options: AnyView? { nil }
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

    init(tint: Color? = nil, @ViewBuilder leading: () -> some View, @ViewBuilder trailing: () -> some View) {
        self.tint = tint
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
