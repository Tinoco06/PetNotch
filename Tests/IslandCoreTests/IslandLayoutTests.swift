import CoreGraphics
import IslandCore
import Testing

private let metrics = IslandMetrics(
    idleInset: 2, compactDrop: 1, peekSide: 30, peekDrop: 28, expandedSize: CGSize(width: 380, height: 160), pointerSlack: 8,
    idleRadius: 10, compactRadius: 10, peekRadius: 16, expandedRadius: 24, topRadius: 6, iconMargin: 4
)
/// El notch del equipo real dentro de su ventana de 480 × 260.
private let notch = CGRect(x: 148, y: 0, width: 184, height: 33)
private let panel = CGRect(x: 0, y: 0, width: 480, height: 260)

private func layout(_ phase: IslandState.Phase, wings: IslandWings = .none, gap: CGFloat = 264) -> IslandLayout {
    IslandLayout(phase: phase, notch: notch, wings: wings, trailingGap: gap, metrics: metrics)
}

@Suite("Medidas de la isla")
struct IslandLayoutTests {
    @Test("En reposo queda por dentro del notch y vigila el notch entero")
    func idle() {
        let idle = layout(.idle)
        #expect(idle.frame == CGRect(x: 150, y: 0, width: 180, height: 31))
        #expect(idle.pointerRegion == notch)
        #expect(idle.topRadius == 0)
        #expect(layout(.hidden) == idle)
    }

    @Test("Si el notch es dibujado, en reposo se ve entero")
    func drawnIdle() {
        var metrics = metrics
        (metrics.idleInset, metrics.idleTopRadius) = (0, 6)
        let idle = IslandLayout(phase: .idle, notch: notch, wings: .none, trailingGap: 264, metrics: metrics)
        #expect(idle.frame == notch)
        #expect(idle.topRadius == 6)
    }

    @Test("Y las alas van dentro: no crece ni depende de los iconos", arguments: [0, 58, 264])
    func drawnWings(gap: CGFloat) {
        var metrics = metrics
        (metrics.idleInset, metrics.compactDrop, metrics.holdsWings) = (0, 0, true)
        let wings = IslandWings(leading: 36, trailing: 60)
        let compact = IslandLayout(phase: .compact, notch: notch, wings: wings, trailingGap: gap, metrics: metrics)
        #expect(compact.frame == notch)
        #expect(compact.showsTrailing && compact.holdsWings)
        let line = IslandLayout(phase: .compact, notch: notch, wings: .none, hasLine: true, trailingGap: gap, metrics: metrics)
        #expect(line.frame.minX == notch.minX - 30)
        #expect(line.frame.maxX == notch.maxX + (gap == 0 ? 0 : 30))
        #expect(!line.showsTrailing)
    }

    @Test("Las alas salen del notch sin moverlo, y bajan un punto más que él")
    func compact() {
        let compact = layout(.compact, wings: IslandWings(leading: 36, trailing: 60))
        #expect(compact.frame == CGRect(x: 112, y: 0, width: 280, height: 34))
        #expect(compact.showsTrailing)
        #expect(compact.pointerRegion == compact.frame)
    }

    @Test("El ala derecha se omite entera si taparía un icono", arguments: [
        (70, true),     // 60 de ala, 6 de curva y 4 de margen
        (69.5, false),
        (20, false),
        (0, false),     // no se sabe qué hay a la derecha
    ] as [(CGFloat, Bool)])
    func trailingGap(gap: CGFloat, fits: Bool) {
        let compact = layout(.compact, wings: IslandWings(leading: 36, trailing: 60), gap: gap)
        #expect(compact.showsTrailing == fits)
        #expect(compact.frame.maxX == notch.maxX + (fits ? 60 : 0))
        #expect(compact.frame.minX == notch.minX - 36)
    }

    @Test("Vistazo y alas nunca pasan del hueco libre", arguments: [IslandState.Phase.compact, .peek], [0, 5, 12, 40, 200])
    func neverCoversIcons(phase: IslandState.Phase, gap: Int) {
        let shape = layout(phase, wings: IslandWings(leading: 36, trailing: 60), gap: CGFloat(gap))
        let reach = shape.frame.maxX + shape.topRadius - notch.maxX
        // La curva superior sobresale 6 pt aunque no haya ala.
        #expect(reach <= max(metrics.topRadius, CGFloat(gap) - metrics.iconMargin))
    }

    @Test("El vistazo contiene las alas: si no, el cursor quedaría fuera al abrirse")
    func peekContainsWings() {
        for wings in [IslandWings.none, IslandWings(leading: 36, trailing: 60), IslandWings(leading: 10, trailing: 12)] {
            let peek = layout(.peek, wings: wings)
            #expect(peek.pointerRegion.contains(layout(.compact, wings: wings).pointerRegion))
            #expect(peek.frame.height == 61)
        }
        #expect(layout(.peek).frame.width == 244)
    }

    @Test("Abierta va centrada en el notch y perdona al cursor unos puntos")
    func expanded() {
        let expanded = layout(.expanded)
        #expect(expanded.frame == CGRect(x: 50, y: 0, width: 380, height: 160))
        #expect(expanded.frame.midX == notch.midX)
        #expect(expanded.pointerRegion == CGRect(x: 42, y: 0, width: 396, height: 168))
        #expect(expanded.pointerRegion.contains(layout(.peek, wings: IslandWings(leading: 60, trailing: 60)).pointerRegion))
    }

    @Test("Todo cabe en la ventana, pegado al borde superior", arguments: IslandState.Phase.allCases)
    func fitsInPanel(phase: IslandState.Phase) {
        let shape = layout(phase, wings: IslandWings(leading: 60, trailing: 60))
        let drawn = shape.frame.insetBy(dx: -shape.topRadius, dy: 0)
        #expect(panel.contains(drawn))
        #expect(panel.contains(shape.pointerRegion))
        #expect(shape.frame.minY == 0)
    }

    @Test("Un notch con decimales los conserva")
    func keepsFractions() {
        let shifted = notch.offsetBy(dx: -0.5, dy: 0)
        let expanded = IslandLayout(phase: .expanded, notch: shifted, wings: .none, trailingGap: 264, metrics: metrics)
        #expect(expanded.frame.midX == shifted.midX)
    }
}
