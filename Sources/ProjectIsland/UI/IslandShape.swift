import SwiftUI

/// Silueta de la isla, colgada del borde superior de la pantalla: arriba, dos curvas cóncavas
/// que la funden con el borde; abajo, esquinas convexas.
///
/// Las curvas de arriba ocupan `topRadius` a cada lado, dentro del rectángulo que recibe.
///
/// `nonisolated`, porque SwiftUI la dibuja desde cualquier hilo: el SDK de macOS 27 exige decirlo.
nonisolated struct IslandShape: Shape {
    var topRadius: CGFloat
    var bottomRadius: CGFloat
    /// Sin el borde superior, para dibujar solo el contorno visible.
    var isOutline = false

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topRadius, bottomRadius) }
        set { (topRadius, bottomRadius) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        // Un muelle puede pasarse de largo: los radios nunca superan el espacio que hay.
        let top = max(0, min(topRadius, rect.height / 2, rect.width / 4))
        let bottom = max(0, min(bottomRadius, rect.height - top, rect.width / 2 - top))
        let left = rect.minX + top, right = rect.maxX - top

        return Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addArc(
                tangent1End: CGPoint(x: left, y: rect.minY),
                tangent2End: CGPoint(x: left, y: rect.minY + top),
                radius: top
            )
            path.addArc(
                tangent1End: CGPoint(x: left, y: rect.maxY),
                tangent2End: CGPoint(x: left + bottom, y: rect.maxY),
                radius: bottom
            )
            path.addArc(
                tangent1End: CGPoint(x: right, y: rect.maxY),
                tangent2End: CGPoint(x: right, y: rect.maxY - bottom),
                radius: bottom
            )
            path.addArc(
                tangent1End: CGPoint(x: right, y: rect.minY),
                tangent2End: CGPoint(x: rect.maxX, y: rect.minY),
                radius: top
            )
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            if !isOutline { path.closeSubpath() }
        }
    }
}
