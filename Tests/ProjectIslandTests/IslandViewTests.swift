import AppKit
import IslandCore
@testable import ProjectIsland
import SwiftUI
import Testing

/// El notch del equipo real dentro de su ventana.
private let notch = CGRect(x: 148, y: 0, width: 184, height: 33)

private func model(
    _ phase: IslandState.Phase, _ content: IslandModel.Content = .empty, wings: IslandWings = .none, gap: CGFloat = 264
) -> IslandModel {
    let model = IslandModel()
    model.notch = notch
    model.phase = phase
    model.content = content
    model.layout = IslandLayout(phase: phase, notch: notch, wings: wings, trailingGap: gap, metrics: DesignTokens.island)
    return model
}

@Suite("Dibujo de la isla")
struct IslandViewTests {
    @Test("En reposo todo lo dibujado queda por dentro del notch", arguments: [ColorScheme.light, .dark])
    func idleIsHidden(scheme: ColorScheme) throws {
        let view = IslandView(model: model(.idle), showsGuides: false).environment(\.colorScheme, scheme)
        let ink = try #require(try Raster(view, size: DesignTokens.panelSize).inkedArea)
        #expect(ink == CGRect(x: 150, y: 0, width: 180, height: 31))
        #expect(notch.contains(ink))
    }

    @Test("Las alas no tapan los iconos de la barra de menús", arguments: [264, 80, 70, 69, 30, 0])
    func compactRespectsIcons(gap: Int) throws {
        let content = CompactView { Text("A") } trailing: { Text("99 %").fixedSize() }
        let wings = IslandWings(leading: DesignTokens.leadingWing, trailing: DesignTokens.trailingWing)
        let view = IslandView(
            model: model(.compact, .compact(id: "x", content), wings: wings, gap: CGFloat(gap)), showsGuides: false
        )
        let ink = try #require(try Raster(view, size: DesignTokens.panelSize).inkedArea)
        // Un punto más que el notch, a todo lo ancho: así no se ve dónde acaba uno y empieza la otra.
        #expect(ink.height == notch.height + DesignTokens.compactDrop)
        // Sin ala derecha queda la curva que une la isla con el borde de la pantalla.
        #expect(ink.maxX <= notch.maxX + max(DesignTokens.island.topRadius, CGFloat(gap)))
    }

    @Test("En un notch dibujado el icono y el dato van dentro, sin que crezca")
    func drawnWings() throws {
        let geometry = try farAwayWithoutNotch()
        let content = CompactView { Color.red.frame(width: 10, height: 10) } trailing: { Color.green.frame(width: 40, height: 10) }
        let model = IslandModel()
        model.notch = geometry.notchFrame(in: geometry.panelFrame(size: DesignTokens.panelSize))
        (model.phase, model.content) = (.compact, .compact(id: "x", content))
        model.layout = IslandLayout(
            phase: .compact, notch: model.notch, wings: IslandWings(leading: 36, trailing: 60), trailingGap: 0,
            metrics: DesignTokens.island(at: geometry)
        )
        let raster = try Raster(IslandView(model: model, showsGuides: false), size: DesignTokens.panelSize)
        #expect(raster.inkedArea == model.notch.insetBy(dx: -6, dy: 0))
        // En el centro de cada ala, a media altura, y negro en medio.
        #expect(raster.color(Int(model.notch.minX + 18) * 2, 30) != 0)
        #expect(raster.color(Int(model.notch.maxX - 30) * 2, 30) != 0)
        #expect(raster.color(Int(model.notch.minX + 60) * 2, 30) == 0)
    }

    @Test("La primera fila de la pantalla forma parte de la isla", arguments: [IslandState.Phase.idle, .compact, .peek, .expanded])
    func topRow(phase: IslandState.Phase) throws {
        let model = model(phase)
        let raster = try Raster(IslandView(model: model, showsGuides: false), size: DesignTokens.panelSize)
        for x in stride(from: model.layout.frame.minX + 1, to: model.layout.frame.maxX - 1, by: 4) {
            #expect(raster.alpha(Int(x * 2), 0) == 255)
        }
    }

    @Test("El texto secundario se aclara con Aumentar contraste")
    func contrast() {
        #expect(DesignTokens.Text.secondaryOpacity(.standard) == 0.6)
        #expect(DesignTokens.Text.secondaryOpacity(.increased) == 0.8)
    }

    @Test("La silueta no se sale de su rectángulo aunque el muelle se pase", arguments: [
        CGSize(width: 180, height: 31), CGSize(width: 380, height: 160), CGSize(width: 20, height: 8), CGSize(width: 1, height: 1),
    ])
    func shapeStaysInside(size: CGSize) {
        let rect = CGRect(origin: .zero, size: size)
        for (top, bottom) in [(0, 10), (6, 24), (-3, -5), (90, 400)] as [(CGFloat, CGFloat)] {
            let bounds = IslandShape(topRadius: top, bottomRadius: bottom).path(in: rect).boundingRect
            #expect(rect.insetBy(dx: -0.01, dy: -0.01).contains(bounds))
        }
    }
}
