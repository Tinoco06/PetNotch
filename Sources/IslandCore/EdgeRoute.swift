import CoreGraphics

/// Camino por el borde de la pantalla: de la esquina inferior izquierda, donde se enchufa el Mac,
/// hacia arriba y hasta el notch.
public struct EdgeRoute {
    /// La ventana que lo contiene, en coordenadas globales y puntos enteros.
    public let frame: CGRect
    /// Dentro de la ventana, con el origen abajo a la izquierda.
    public let path: CGPath

    /// - Parameters:
    ///   - inset: separación entre el centro del trazo y el borde. Con la mitad de su ancho, lo toca.
    ///   - cornerRadius: curva de la esquina superior. La pantalla la tiene redondeada.
    ///   - reach: cuánto entra en el notch, para que no se vea dónde acaba.
    public init(to geometry: NotchGeometry, inset: CGFloat, cornerRadius: CGFloat, reach: CGFloat) {
        let screen = geometry.screen
        let end = geometry.notch.minX - screen.minX + min(reach, geometry.notch.width / 2)
        frame = CGRect(x: screen.minX, y: screen.minY, width: end.rounded(.up), height: screen.height)

        let top = screen.height - inset
        let path = CGMutablePath()
        path.move(to: CGPoint(x: inset, y: 0))
        path.addArc(tangent1End: CGPoint(x: inset, y: top), tangent2End: CGPoint(x: end, y: top), radius: cornerRadius)
        path.addLine(to: CGPoint(x: end, y: top))
        self.path = path
    }
}
