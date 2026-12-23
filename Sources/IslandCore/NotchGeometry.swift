import CoreGraphics

/// Lo que macOS informa de una pantalla, sin interpretar.
public struct ScreenMetrics: Sendable, Equatable {
    /// Marco en coordenadas globales de AppKit: origen abajo a la izquierda.
    public var frame: CGRect
    /// Alto de la franja que ocupa la cámara. 0 si no hay.
    public var topInset: CGFloat
    /// Ancho de las zonas visibles a cada lado de la cámara.
    public var leftAuxWidth: CGFloat?
    public var rightAuxWidth: CGFloat?
    /// Píxeles de render por punto.
    public var scale: CGFloat

    public init(frame: CGRect, topInset: CGFloat, leftAuxWidth: CGFloat?, rightAuxWidth: CGFloat?, scale: CGFloat) {
        self.frame = frame
        self.topInset = topInset
        self.leftAuxWidth = leftAuxWidth
        self.rightAuxWidth = rightAuxWidth
        self.scale = scale
    }
}

/// Dónde está el notch, en coordenadas globales de AppKit.
///
/// Se mide desde el centro de la pantalla. macOS no da el tamaño del notch, sino el espacio
/// libre a cada lado, redondeado a puntos enteros y no siempre igual. Tomarlo tal cual hacía
/// que la isla sobresaliera por la derecha. El notch físico está centrado, así que se toma el
/// lado que menos hueco le deja y se repite en el otro.
///
/// La pantalla no siempre empieza en (0, 0): con un monitor externo, su origen puede ser
/// cualquiera, incluso negativo.
///
/// Decimales: si la pantalla tiene un ancho impar, su centro cae en medio punto. `notch` lo
/// conserva, porque redondearlo movería la isla. La ventana sí se redondea, y
/// `notchFrame(in:)` devuelve la diferencia para compensarla al dibujar.
public struct NotchGeometry: Sendable, Equatable {
    public let screen: CGRect
    public let notch: CGRect
    /// Píxeles de render por punto. Lo usa la mascota para dibujarse nítida.
    public let scale: CGFloat

    /// `nil` si la pantalla no tiene notch o sus datos no son coherentes.
    public init?(_ metrics: ScreenMetrics) {
        guard metrics.topInset > 0,
              let left = metrics.leftAuxWidth, left > 0,
              let right = metrics.rightAuxWidth, right > 0
        else { return nil }

        screen = metrics.frame
        scale = metrics.scale
        let halfWidth = screen.width / 2 - max(left, right)
        guard halfWidth > 0 else { return nil }
        notch = CGRect(
            x: screen.midX - halfWidth,
            y: screen.maxY - metrics.topInset,
            width: halfWidth * 2,
            height: metrics.topInset
        )
    }

    /// Marco de una ventana centrada en el notch y pegada al borde superior.
    ///
    /// Va en puntos enteros porque AppKit recorta los decimales de la posición. Si el centro
    /// cae en medio punto, la ventana queda desviada 0,5 pt, que recoge `notchFrame(in:)`.
    public func panelFrame(size: CGSize) -> CGRect {
        CGRect(
            x: (notch.midX - size.width / 2).rounded(),
            y: notch.maxY.rounded(.up) - size.height,
            width: size.width,
            height: size.height
        )
    }

    /// El notch visto desde dentro de una ventana, con el origen arriba a la izquierda.
    public func notchFrame(in panel: CGRect) -> CGRect {
        CGRect(
            x: notch.minX - panel.minX,
            y: panel.maxY - notch.maxY,
            width: notch.width,
            height: notch.height
        )
    }

    /// Espacio libre entre el notch y el primer icono de la barra de menús a su derecha.
    ///
    /// - Parameter whenEmpty: lo que se supone sin iconos a la vista. Por defecto 0: si no se sabe
    ///   qué hay, es más seguro no ocupar nada.
    public func trailingGap(before menuBarItems: [CGRect], whenEmpty: CGFloat = 0) -> CGFloat {
        let first = menuBarItems.filter { $0.intersects(strip) }.map(\.minX).min()
        return first.map { max(0, $0 - notch.maxX) } ?? whenEmpty
    }

    /// Si alguna de esas barras de menús está a la vista junto al notch. Cuando se oculta sola, macOS
    /// la retira o la saca de la pantalla.
    public func hasMenuBar(_ bars: [CGRect]) -> Bool { bars.contains { $0.intersects(strip) } }

    /// Franja de la barra de menús a la derecha del notch.
    private var strip: CGRect {
        CGRect(x: notch.maxX, y: notch.minY, width: screen.maxX - notch.maxX, height: notch.height)
    }
}
