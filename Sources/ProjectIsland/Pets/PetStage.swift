import CoreGraphics
import IslandCore
import PetCore

/// El escenario de la mascota en una pantalla: dónde pisa, a qué tamaño y hasta dónde llega.
///
/// Es el único sitio donde los puntos de la pantalla se convierten en píxeles de arte.
struct PetStage: Equatable {
    /// Medidas en puntos. Se calibran en pantalla (spike S2).
    enum Limits {
        /// Corta: no se puede saber dónde acaban los menús de la app activa.
        static let left: CGFloat = 50
        static let right: CGFloat = 140
        /// Aire hasta el primer icono de la barra de menús.
        static let iconMargin: CGFloat = 8
        /// A esta distancia ya se fija en el cursor.
        static let reach: CGFloat = 120
    }

    let geometry: NotchGeometry
    /// Lienzo, en píxeles de arte.
    let canvas: CGSize
    /// Puntos que mide un píxel de arte. Siempre un número entero de píxeles de render.
    let pixel: CGFloat
    /// La ventana, en coordenadas globales. No se mueve: se mueve la mascota dentro.
    let window: CGRect
    /// El suelo bajo el centro del notch, dentro de la ventana y con el origen abajo a la izquierda.
    let origin: CGPoint

    /// - Parameter renderPixels: píxeles de render por píxel de arte, para comparar tamaños.
    init(geometry: NotchGeometry, manifest: PetManifest, renderPixels: Int? = DebugOptions.petScale) {
        let notch = geometry.notch, scale = geometry.scale
        self.geometry = geometry
        canvas = CGSize(width: manifest.width, height: manifest.height)
        // El mayor tamaño con el que cabe en el alto del notch.
        let fitting = (notch.height * scale / canvas.height).rounded(.down)
        pixel = max(1, renderPixels.map { CGFloat($0) } ?? fitting) / scale

        window = geometry.panelFrame(size: CGSize(
            width: (notch.width + 2 * (Limits.right + Limits.reach)).rounded(.up),
            height: (notch.height + Limits.reach).rounded(.up)
        ))
        // Pisa donde acaba la isla en reposo. Más abajo se le verían los pies al pasar por detrás.
        let floor = ((notch.height - DesignTokens.island(at: geometry).idleInset) * scale).rounded(.down) / scale
        origin = CGPoint(
            x: (geometry.notchFrame(in: window).midX * scale).rounded() / scale,
            y: window.height - floor
        )
    }

    /// - Parameters:
    ///   - gap: espacio libre entre el notch y el primer icono de la barra de menús.
    ///   - avoidsWings: si la isla tiene las alas fuera un buen rato.
    func zone(gap: CGFloat, avoidsWings: Bool = false) -> PetZone {
        // En un notch dibujado van dentro.
        let avoidsWings = avoidsWings && !geometry.isDrawn
        return PetZone(
            notchWidth: geometry.notch.width,
            left: Limits.left,
            right: min(Limits.right, gap - Limits.iconMargin),
            leftCover: avoidsWings ? DesignTokens.leadingWing : 0,
            rightCover: avoidsWings ? DesignTokens.trailingWing : 0,
            petWidth: Int(canvas.width),
            pixel: pixel
        )
    }
}
