import AppKit
import IslandCore
import PetCore
@testable import ProjectIsland
import Testing

private let manifest = PetManifest(id: "x", name: "X", canvas: [32, 22], clips: [:])

private func geometry(width: CGFloat, height: CGFloat, notch: CGFloat, inset: CGFloat, scale: CGFloat) throws -> NotchGeometry {
    try #require(NotchGeometry(ScreenMetrics(
        frame: CGRect(x: 0, y: 0, width: width, height: height), topInset: inset,
        leftAuxWidth: (width - notch) / 2, rightAuxWidth: (width - notch) / 2, scale: scale
    )))
}

@Suite("Escenario de la mascota")
struct PetStageTests {
    @Test("En el equipo real: 1,5 pt por píxel y dos puntos por encima del borde del notch")
    func referenceMac() throws {
        let stage = PetStage(geometry: try farAway(), manifest: manifest, renderPixels: nil)
        #expect(stage.pixel == 1.5)
        #expect(stage.window.size == CGSize(width: 704, height: 153))
        #expect(stage.window.midX == (try farAway()).notch.midX)
        #expect(stage.window.maxY == 1107)
        #expect(stage.origin == CGPoint(x: 352, y: 122))
        #expect(stage.zone(gap: 264) == PetZone(notchWidth: 184, left: 50, right: 140, petWidth: 32, pixel: 1.5))
        #expect(stage.zone(gap: 60) == PetZone(notchWidth: 184, left: 50, right: 52, petWidth: 32, pixel: 1.5))
    }

    @Test("En cualquier resolución usa píxeles enteros, pisa en la rejilla y cabe en la ventana", arguments: [
        (1710.0, 1107.0, 184.0, 33.0, 2.0), (1920, 1243, 208, 37.5, 2), (1440, 932, 156, 28, 2), (1280, 828, 138, 25, 2),
        (1147, 745, 125, 22, 2), (1710, 1107, 184, 33, 1),
    ])
    func alignment(width: Double, height: Double, notch: Double, inset: Double, scale: Double) throws {
        let stage = PetStage(
            geometry: try geometry(width: width, height: height, notch: notch, inset: inset, scale: scale),
            manifest: manifest, renderPixels: nil
        )
        #expect((stage.pixel * scale).rounded() == stage.pixel * scale)
        #expect(stage.pixel * 22 <= inset)
        #expect((stage.origin.x * scale).rounded() == stage.origin.x * scale)
        #expect((stage.origin.y * scale).rounded() == stage.origin.y * scale)
        #expect(stage.window == stage.window.integral)

        let zone = stage.zone(gap: 1000)
        for x in [zone.range.lowerBound, zone.range.upperBound] {
            let centre = stage.origin.x + CGFloat(x) * stage.pixel
            #expect(centre - 16 * stage.pixel >= 0 && centre + 16 * stage.pixel <= stage.window.width)
        }
    }

    @Test("Junto a un notch dibujado cabe en la barra de menús, pisa donde acaba y se puede esconder", arguments: [
        (1408, 31, 2), (1204, 25, 2), (2240, 31, 2), (1920, 25, 1), (1080, 25, 1),
    ] as [(CGFloat, CGFloat, CGFloat)])
    func drawnNotch(width: CGFloat, menuBar: CGFloat, scale: CGFloat) throws {
        let screen = ScreenMetrics(
            frame: CGRect(x: 0, y: 0, width: width, height: 900), topInset: 0, leftAuxWidth: nil, rightAuxWidth: nil, scale: scale
        )
        let geometry = try #require(NotchGeometry.choose(from: [screen], menuBarHeight: menuBar))
        let stage = PetStage(geometry: geometry, manifest: manifest, renderPixels: nil)
        #expect((stage.pixel * scale).rounded() == stage.pixel * scale)
        #expect(stage.pixel * 22 <= geometry.notch.height)
        #expect(stage.origin.y == stage.window.height - geometry.notch.height)
        #expect(screen.frame.contains(stage.window))

        let zone = stage.zone(gap: 1000)
        #expect(zone.spots.count == 2)
        #expect(stage.pixel * 32 <= geometry.notch.width)
        // Las alas van dentro del notch: no le quitan sitio.
        #expect(stage.zone(gap: 1000, avoidsWings: true) == zone)
        // Aunque macOS no diga dónde están los iconos, sale por los dos lados.
        #expect(stage.zone(gap: MenuBarGap.blind).spots.count == 2)
    }

    @Test("Se puede forzar el tamaño para compararlo", arguments: [2, 3, 4])
    func forced(pixels: Int) throws {
        let stage = PetStage(geometry: try farAway(), manifest: manifest, renderPixels: pixels)
        #expect(stage.pixel == CGFloat(pixels) / 2)
    }
}
