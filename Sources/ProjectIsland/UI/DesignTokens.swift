import IslandCore
import SwiftUI

/// Medidas, colores y movimiento. Se calibran en pantalla: ver docs/UI_DESIGN_GUIDELINES.md.
enum DesignTokens {
    /// Ventana fija: caben la isla expandida con cuatro tarjetas, su rebote y su sombra.
    static let panelSize = CGSize(width: 480, height: 320)

    /// En reposo la isla queda estos puntos por dentro del notch, a los lados y por abajo.
    /// Absorbe el redondeo de macOS y el ángulo desde el que se mira. No se pierde nada: ahí
    /// no hay píxeles. Con 0, asoma.
    static let idleInset: CGFloat = 2

    /// macOS redondea el alto del notch, y el de verdad baja algo más: con 0, las alas acababan un
    /// píxel antes y se veía el escalón. De más no se nota, porque el borde pasa por debajo del notch.
    static let compactDrop: CGFloat = 1

    static let island = IslandMetrics(
        idleInset: idleInset,
        compactDrop: compactDrop,
        peekSide: 30,
        peekDrop: 28,
        expandedSize: CGSize(width: 380, height: 160),
        pointerSlack: 8,
        // Si esta curva fuera menor que la del notch, asomarían las esquinas.
        idleRadius: 10,
        compactRadius: 10,
        peekRadius: 16,
        expandedRadius: 24,
        topRadius: 6,
        iconMargin: 4
    )

    /// Un notch dibujado es la propia isla en reposo: se ve entero, con las mismas curvas que abierta, y los
    /// datos le caben dentro.
    static func island(at geometry: NotchGeometry?) -> IslandMetrics {
        var metrics = island
        guard geometry?.isDrawn == true else { return metrics }
        (metrics.idleInset, metrics.compactDrop) = (0, 0)
        metrics.idleTopRadius = metrics.topRadius
        metrics.holdsWings = true
        return metrics
    }

    /// El panel abierto crece con cada fila de tarjetas. Con dos mide lo que dice `island`.
    static func expandedHeight(rows: Int) -> CGFloat { 40 + 60 * CGFloat(max(1, rows)) }

    /// Alto de una tarjeta que ocupa varias de las filas del panel. Se reparten lo que deja el notch.
    static func cardHeight(rows: Int, of total: Int, below notch: CGFloat) -> CGFloat {
        let space = expandedHeight(rows: total) - notch - panelTop - panelPadding
        let row = (space - cardSpacing * CGFloat(total - 1)) / CGFloat(max(1, total))
        return row * CGFloat(rows) + cardSpacing * CGFloat(rows - 1)
    }

    /// Contorno y resplandor de un aviso con color.
    static let tintWidth: CGFloat = 1.5
    static let tintGlow: (opacity: Double, radius: CGFloat) = (0.45, 7)

    /// Ala izquierda: solo un icono. Puede tapar menús de la app activa, así que va corta.
    static let leadingWing: CGFloat = 36
    /// Ala derecha: el dato.
    static let trailingWing: CGFloat = 60

    /// Separación entre el borde del panel abierto y sus tarjetas.
    static let panelPadding: CGFloat = 12
    /// Entre el notch y la primera tarjeta.
    static let panelTop: CGFloat = 4
    static let cardSpacing: CGFloat = 8
    /// Concéntrico con el panel: su radio menos la separación.
    static let cardRadius: CGFloat = 12
    static let cardFill = Color.white.opacity(0.1)
    /// Botones dentro de una tarjeta.
    static let controlFill = Color.white.opacity(0.15)

    enum Motion {
        static let showCompact = Animation.spring(duration: 0.35, bounce: 0.15)
        static let peek = Animation.spring(duration: 0.30, bounce: 0.20)
        static let expand = Animation.spring(duration: 0.45, bounce: 0.20)
        /// Sin rebote: descubriría el notch.
        static let collapse = Animation.spring(duration: 0.35, bounce: 0)
        /// Con Reducir movimiento, todo son fundidos.
        static let reduced = Animation.easeInOut(duration: 0.2)

        /// El contenido entra después que la forma y sale antes.
        static let contentIn = Animation.easeOut(duration: 0.2).delay(0.08)
        static let contentOut = Animation.easeOut(duration: 0.1)
    }

    enum Text {
        static let compact = Font.system(size: 12, weight: .semibold)
        static let body = Font.system(size: 13)
        static let detail = Font.system(size: 11)
        static let title = Font.system(size: 15, weight: .semibold)

        nonisolated static func secondaryOpacity(_ contrast: ColorSchemeContrast) -> Double {
            contrast == .increased ? 0.8 : 0.6
        }
    }
}

/// Texto secundario sobre la isla. El del sistema no se aclara con Aumentar contraste.
struct IslandSecondaryStyle: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> some ShapeStyle {
        Color.white.opacity(DesignTokens.Text.secondaryOpacity(environment.colorSchemeContrast))
    }
}

extension ShapeStyle where Self == IslandSecondaryStyle {
    static var islandSecondary: IslandSecondaryStyle { IslandSecondaryStyle() }
}
