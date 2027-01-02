import CoreGraphics

/// Medidas de la isla. Los valores concretos están en `DesignTokens`.
public struct IslandMetrics: Sendable, Equatable {
    /// En reposo, cuánto queda por dentro del notch a los lados y por abajo.
    public var idleInset: CGFloat
    /// Con las alas fuera, cuánto baja por debajo del notch para que se vea una sola línea.
    public var compactDrop: CGFloat
    /// Cuánto asoma el vistazo a cada lado del notch.
    public var peekSide: CGFloat
    /// Cuánto baja el vistazo por debajo del notch.
    public var peekDrop: CGFloat
    /// Tamaño del panel abierto, con la franja del notch incluida.
    public var expandedSize: CGSize
    /// Lo que el cursor puede salirse del panel abierto sin cerrarlo.
    public var pointerSlack: CGFloat
    /// Esquinas inferiores en cada fase.
    public var idleRadius: CGFloat
    public var compactRadius: CGFloat
    public var peekRadius: CGFloat
    public var expandedRadius: CGFloat
    /// Curva cóncava que une la isla con el borde de la pantalla. Asoma por fuera de `frame`.
    public var topRadius: CGFloat
    /// La misma, en reposo. Con un notch de verdad se vería.
    public var idleTopRadius: CGFloat
    /// Separación mínima entre la isla y el primer icono de la barra de menús.
    public var iconMargin: CGFloat
    /// En un notch dibujado no hay cámara en medio: las alas van dentro, y no tapan nada.
    public var holdsWings = false

    public init(
        idleInset: CGFloat, compactDrop: CGFloat, peekSide: CGFloat, peekDrop: CGFloat, expandedSize: CGSize, pointerSlack: CGFloat,
        idleRadius: CGFloat, compactRadius: CGFloat, peekRadius: CGFloat, expandedRadius: CGFloat,
        topRadius: CGFloat, idleTopRadius: CGFloat = 0, iconMargin: CGFloat
    ) {
        self.idleInset = idleInset
        self.compactDrop = compactDrop
        self.peekSide = peekSide
        self.peekDrop = peekDrop
        self.expandedSize = expandedSize
        self.pointerSlack = pointerSlack
        self.idleRadius = idleRadius
        self.compactRadius = compactRadius
        self.peekRadius = peekRadius
        self.expandedRadius = expandedRadius
        self.topRadius = topRadius
        self.idleTopRadius = idleTopRadius
        self.iconMargin = iconMargin
    }
}

/// Lo que ocupa una actividad a cada lado del notch.
public struct IslandWings: Sendable, Equatable {
    public var leading: CGFloat
    public var trailing: CGFloat

    public static let none = IslandWings(leading: 0, trailing: 0)

    public init(leading: CGFloat, trailing: CGFloat) {
        self.leading = leading
        self.trailing = trailing
    }
}

/// Dónde se dibuja la isla en cada fase y dónde se la considera bajo el cursor.
public struct IslandLayout: Sendable, Equatable {
    /// Dentro de la ventana, con el origen arriba a la izquierda y sin las curvas superiores.
    public let frame: CGRect
    /// Zona que se vigila para saber si el cursor está encima.
    public let pointerRegion: CGRect
    public let topRadius: CGFloat
    public let bottomRadius: CGFloat
    /// `false` si el dato del ala derecha no cabe sin tapar iconos.
    public let showsTrailing: Bool
    /// Si las alas van dentro del notch y no a sus lados.
    public let holdsWings: Bool

    /// - Parameters:
    ///   - notch: el notch dentro de la ventana, con el origen arriba a la izquierda.
    ///   - wings: lo que pide la actividad en curso.
    ///   - hasLine: si la actividad va en una línea por debajo del notch, con la forma del vistazo.
    ///   - trailingGap: hueco libre hasta el primer icono a la derecha del notch.
    public init(
        phase: IslandState.Phase, notch: CGRect, wings: IslandWings, hasLine: Bool = false, trailingGap: CGFloat,
        metrics: IslandMetrics
    ) {
        let limit = max(0, trailingGap - metrics.topRadius - metrics.iconMargin)
        // El ala derecha se omite si no cabe entera. Un dato cortado no informa.
        let fits = wings.trailing > 0 && (metrics.holdsWings || wings.trailing <= limit)
        let wings = metrics.holdsWings ? .none : IslandWings(leading: wings.leading, trailing: fits ? wings.trailing : 0)
        holdsWings = metrics.holdsWings

        switch phase {
        case .hidden, .idle:
            frame = CGRect(
                x: notch.minX + metrics.idleInset,
                y: notch.minY,
                width: max(0, notch.width - metrics.idleInset * 2),
                height: max(0, notch.height - metrics.idleInset)
            )
            pointerRegion = notch
            topRadius = metrics.idleTopRadius
            bottomRadius = metrics.idleRadius
            showsTrailing = false
        case .compact where !hasLine:
            frame = Self.extending(notch, by: wings, down: metrics.compactDrop)
            pointerRegion = frame
            topRadius = metrics.topRadius
            bottomRadius = metrics.compactRadius
            showsTrailing = fits
        case .compact, .peek:
            // Nunca más estrecho que las alas: si encogiera, el cursor podría quedar fuera y
            // la isla se abriría y cerraría sin parar.
            let sides = IslandWings(
                leading: max(wings.leading, metrics.peekSide),
                trailing: max(wings.trailing, min(metrics.peekSide, limit))
            )
            frame = Self.extending(notch, by: sides, down: metrics.peekDrop)
            pointerRegion = frame
            topRadius = metrics.topRadius
            bottomRadius = metrics.peekRadius
            showsTrailing = fits
        case .expanded:
            frame = CGRect(
                x: notch.midX - metrics.expandedSize.width / 2,
                y: notch.minY,
                width: metrics.expandedSize.width,
                height: metrics.expandedSize.height
            )
            pointerRegion = CGRect(
                x: frame.minX - metrics.pointerSlack,
                y: frame.minY,
                width: frame.width + metrics.pointerSlack * 2,
                height: frame.height + metrics.pointerSlack
            )
            topRadius = metrics.topRadius
            bottomRadius = metrics.expandedRadius
            showsTrailing = false
        }
    }

    private static func extending(_ notch: CGRect, by wings: IslandWings, down: CGFloat) -> CGRect {
        CGRect(
            x: notch.minX - wings.leading,
            y: notch.minY,
            width: notch.width + wings.leading + wings.trailing,
            height: notch.height + down
        )
    }
}
