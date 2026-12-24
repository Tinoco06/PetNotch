import AppKit
import IslandCore
@testable import ProjectIsland
import Testing

@Suite("Luz del cargador")
struct EdgeLightTests {
    /// Pequeña, para dibujarla deprisa: 400 × 300 con un notch de 100 × 30.
    private func small() throws -> NotchGeometry {
        try #require(NotchGeometry(ScreenMetrics(
            frame: CGRect(x: 0, y: 0, width: 400, height: 300), topInset: 30, leftAuxWidth: 150, rightAuxWidth: 150, scale: 2
        )))
    }

    /// Verde de verdad en ese punto, con el origen arriba a la izquierda.
    private func isLit(_ raster: Raster, _ x: Int, _ y: Int) -> Bool { raster.alpha(x * 2, y * 2) > 200 }

    @Test("Sube por la izquierda, dobla y llega al notch; luego se vacía dentro de él")
    func journey() throws {
        let route = EdgeLight.route(to: try small())
        // El mismo instante para las dos cosas: así no importa lo que tarde el Mac en prepararlo.
        let start = CACurrentMediaTime()
        let layer = EdgeLight.layer(route, color: .green, scale: 2, start: start)
        let compositor = try Compositor(layer, size: route.frame.size)
        func picture(_ time: TimeInterval) throws -> Raster {
            try compositor.picture(at: start + time)
        }
        // Antes de salir no hay nada; al principio solo se ve abajo.
        #expect(!isLit(try picture(-0.05), 2, 150))
        let rising = try picture(EdgeLight.travel * 0.4)
        #expect(isLit(rising, 2, 290) && !isLit(rising, 100, 2))
        // Al llegar, el camino entero.
        let arrival = try picture(EdgeLight.travel)
        for (x, y) in [(2, 290), (2, 150), (2, 30), (30, 2), (100, 2), (145, 2)] { #expect(isLit(arrival, x, y), "\(x), \(y)") }
        // Nada cruza la pantalla.
        for (x, y) in [(40, 40), (100, 150), (20, 280)] { #expect(arrival.alpha(x * 2, y * 2) == 0) }
        // Se vacía desde abajo.
        let draining = try picture(EdgeLight.travel + EdgeLight.drain * 0.8)
        #expect(!isLit(draining, 2, 290) && isLit(draining, 145, 2))
        #expect(try picture(EdgeLight.travel + EdgeLight.drain + 0.05).inkedArea == nil)
    }

    @Test("Avisa una sola vez al llegar, y al acabar suelta su ventana")
    func lifecycle() async throws {
        let light = EdgeLight(), clock = ContinuousClock.now
        var arrivals = 0
        light.run(.green, to: try farAway(), showsInFullScreen: false) { arrivals += 1 }
        #expect(light.isRunning && arrivals == 0)
        try await eventually { arrivals == 1 }
        #expect(ContinuousClock.now - clock >= .seconds(EdgeLight.travel))
        try await eventually { !light.isRunning }
        #expect(arrivals == 1)
    }

    @Test("Si se repite antes de llegar, solo cuenta la última")
    func restarted() async throws {
        let light = EdgeLight()
        var arrivals: [Int] = []
        light.run(.green, to: try farAway(), showsInFullScreen: false) { arrivals.append(1) }
        light.run(.green, to: try farAway(), showsInFullScreen: false) { arrivals.append(2) }
        try await eventually { !light.isRunning }
        #expect(arrivals == [2])
    }

    @Test("Sin isla a la vista no hay luz, y el aviso no espera")
    func hidden() throws {
        let island = IslandController(sight: { _ in .clear })
        island.followsPointer = false
        island.update(try farAway(), isDisplayAwake: false)
        var arrived = false
        island.shine(.green) { arrived = true }
        #expect(arrived)
    }
}
