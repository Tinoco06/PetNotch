import CoreGraphics
import IslandCore
import Testing

@Suite("Modo concentración")
struct FocusModeTests {
    @Test("Quien lo pide lo devuelve como estaba")
    func borrowed() {
        var focus = FocusMode()
        focus.hold(true)
        focus.hold(true)
        #expect(focus.isOn)
        focus.hold(false)
        #expect(!focus.isOn)
    }

    @Test("Si ya lo había puesto el usuario, nadie se lo quita")
    func alreadyOn() {
        var focus = FocusMode()
        focus.toggle()
        focus.hold(true)
        focus.hold(false)
        #expect(focus.isOn)
    }

    @Test("Si el usuario lo quita a mitad, no vuelve; y si lo pone él, se queda")
    func userWins() {
        var focus = FocusMode()
        focus.hold(true)
        focus.toggle()
        #expect(!focus.isOn)
        focus.hold(false)
        #expect(!focus.isOn)

        focus.hold(true)
        focus.toggle()
        focus.toggle()
        focus.hold(false)
        #expect(focus.isOn)
    }

    private let start = ContinuousClock.now
    private func activity(_ id: String, _ priority: Activity.Priority, seconds: Int? = nil) -> Activity {
        Activity(id: id, module: "x", priority: priority, duration: seconds.map { .seconds($0) })
    }

    @Test("Lo pasajero no se ve; lo importante y lo que está en marcha, sí")
    func hidesTransient() {
        var island = IslandState()
        island.handle(.available(true), at: start)
        island.handle(.focusMode(true), at: start)
        island.handle(.post(activity("cargador", .transient, seconds: 3)), at: start)
        #expect(island.phase == .idle)
        island.handle(.post(activity("pomodoro", .ongoing)), at: start)
        island.handle(.post(activity("tarea", .transient, seconds: 6)), at: start)
        #expect(island.activity?.id == "pomodoro")
        island.handle(.post(activity("batería", .critical, seconds: 4)), at: start)
        #expect(island.activity?.id == "batería")
    }

    @Test("Al quitarlo no salen de golpe los avisos que ya han pasado")
    func noBacklog() {
        var island = IslandState()
        island.handle(.available(true), at: start)
        island.handle(.focusMode(true), at: start)
        island.handle(.post(activity("viejo", .transient, seconds: 3)), at: start)
        island.handle(.focusMode(false), at: start + .seconds(60))
        #expect(island.phase == .idle && island.deadline == nil)
        island.handle(.post(activity("nuevo", .transient, seconds: 3)), at: start + .seconds(60))
        #expect(island.phase == .compact)
    }
}

@Suite("Camino por el borde de la pantalla")
struct EdgeRouteTests {
    private func geometry(x: CGFloat = 0, y: CGFloat = 0, width: CGFloat = 1710) throws -> NotchGeometry {
        let side = (width - 184) / 2
        return try #require(NotchGeometry(ScreenMetrics(
            frame: CGRect(x: x, y: y, width: width, height: 1107), topInset: 33, leftAuxWidth: side, rightAuxWidth: side, scale: 2
        )))
    }

    @Test("Sale de la esquina inferior izquierda, sube y acaba dentro del notch", arguments: [
        (0.0, 0.0, 1710.0), (-1710, 300, 1710), (0, 0, 1711),
    ])
    func route(x: Double, y: Double, width: Double) throws {
        let geometry = try geometry(x: x, y: y, width: width)
        let route = EdgeRoute(to: geometry, inset: 2, cornerRadius: 12, reach: 10)
        #expect(route.frame.origin == geometry.screen.origin && route.frame.height == geometry.screen.height)
        #expect(route.frame == route.frame.integral)

        var points: [CGPoint] = []
        route.path.applyWithBlock { element in
            guard element.pointee.type != .addCurveToPoint else { return }
            points.append(element.pointee.points[0])
        }
        #expect(points.first == CGPoint(x: 2, y: 0))
        let end = try #require(points.last)
        #expect(end.y == 1105)
        #expect(end.x + geometry.screen.minX == geometry.notch.minX + 10)
        // Pegado al borde: nada cruza la pantalla.
        let box = route.path.boundingBoxOfPath
        #expect(box.minX == 2 && box.maxY == 1105 && box.maxX <= route.frame.width)
    }
}
