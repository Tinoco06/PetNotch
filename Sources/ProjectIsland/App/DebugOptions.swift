import Foundation

/// Opciones para validar a ojo y para medir. Se pasan al abrir la app:
/// `scripts/run.sh debug -NotchGuides YES`
///
/// No existen en release. La configuración `measure` es release con ellas.
enum DebugOptions {
    #if DEBUG || MEASURE
    /// Pinta la isla de rojo y contornea el notch calculado en verde.
    static let notchGuides = UserDefaults.standard.bool(forKey: "NotchGuides")
    /// Tarjetas de cristal en el panel abierto (spike S3).
    static let glassCards = UserDefaults.standard.bool(forKey: "GlassCards")
    /// Recorre o mantiene estados sin usar el cursor: ver `Demo`.
    static let demo = UserDefaults.standard.string(forKey: "Demo")
    /// La mascota hace casi siempre esto: idle, walk, play, react o sleep.
    static let petState = UserDefaults.standard.string(forKey: "PetState")
    /// Píxeles de render por píxel de arte (spike S2). Sin ella, el mayor que cabe.
    static let petScale = UserDefaults.standard.object(forKey: "PetScale") == nil
        ? nil : UserDefaults.standard.integer(forKey: "PetScale")
    /// La mascota se desliza en vez de avanzar con cada fotograma (spike S2).
    static let petSmooth = UserDefaults.standard.bool(forKey: "PetSmooth")
    #else
    static let notchGuides = false
    static let glassCards = false
    static let petScale: Int? = nil
    #endif
}
