import IslandCore
import Testing

private let start = ContinuousClock.now

private func activity(_ id: String, _ priority: Activity.Priority, lasting duration: Duration? = nil) -> Activity {
    Activity(id: id, module: "module-\(id)", priority: priority, duration: duration)
}

@Suite("Arbitraje de actividades")
struct ActivityArbiterTests {
    @Test("Vacío no enseña nada ni programa nada")
    func empty() {
        let arbiter = ActivityArbiter()
        #expect(arbiter.current == nil)
        #expect(arbiter.nextExpiry == nil)
    }

    @Test("Gana la mayor prioridad, llegue cuando llegue", arguments: [true, false])
    func priority(criticalFirst: Bool) {
        var arbiter = ActivityArbiter()
        let critical = activity("battery", .critical, lasting: .seconds(4))
        let transient = activity("volume", .transient, lasting: .seconds(1))
        for item in criticalFirst ? [critical, transient] : [transient, critical] {
            arbiter.post(item, at: start)
        }
        #expect(arbiter.current == critical)
    }

    @Test("A igualdad de prioridad, la más reciente")
    func mostRecent() {
        var arbiter = ActivityArbiter()
        arbiter.post(activity("a", .transient, lasting: .seconds(5)), at: start)
        arbiter.post(activity("b", .transient, lasting: .seconds(5)), at: start + .seconds(1))
        #expect(arbiter.current?.id == "b")
        // Renovar la primera la vuelve a poner delante.
        arbiter.post(activity("a", .transient, lasting: .seconds(5)), at: start + .seconds(2))
        #expect(arbiter.current?.id == "a")
    }

    @Test("Al caducar la temporal vuelve la que había debajo")
    func fallsBack() {
        var arbiter = ActivityArbiter()
        arbiter.post(activity("music", .ongoing), at: start)
        arbiter.post(activity("volume", .transient, lasting: .milliseconds(1500)), at: start)
        #expect(arbiter.current?.id == "volume")

        arbiter.expire(at: start + .milliseconds(1499))
        #expect(arbiter.current?.id == "volume")
        arbiter.expire(at: start + .milliseconds(1500))
        #expect(arbiter.current?.id == "music")
        #expect(arbiter.nextExpiry == nil)
    }

    @Test("Publicar el mismo id lo renueva, no lo apila")
    func renews() {
        var arbiter = ActivityArbiter()
        for step in 0..<10 {
            arbiter.post(activity("volume", .transient, lasting: .seconds(1)), at: start + .milliseconds(step * 100))
        }
        #expect(arbiter.nextExpiry == start + .milliseconds(1900))
        arbiter.end("volume")
        #expect(arbiter.current == nil)
    }

    @Test("Lo que espera a ser visto no caduca sin nadie delante, y al volver tiene su tiempo entero")
    func waitsToBeSeen() {
        var arbiter = ActivityArbiter()
        let reminder = Activity(id: "r", module: "x", priority: .critical, duration: .seconds(20), waitsToBeSeen: true)
        arbiter.setSeen(false, at: start)
        arbiter.post(reminder, at: start)
        arbiter.post(activity("tarea", .critical, lasting: .seconds(10)), at: start)
        // Solo la otra hace falta mirarla.
        #expect(arbiter.nextExpiry == start + .seconds(10))
        arbiter.expire(at: start + .seconds(3600))
        #expect(arbiter.current == reminder && arbiter.nextExpiry == nil)
        arbiter.setSeen(true, at: start + .seconds(7200))
        #expect(arbiter.nextExpiry == start + .seconds(7220))

        // Interrumpida a mitad, también vuelve entera.
        arbiter.setSeen(false, at: start + .seconds(7210))
        arbiter.expire(at: start + .seconds(9000))
        arbiter.setSeen(true, at: start + .seconds(9000))
        #expect(arbiter.nextExpiry == start + .seconds(9020))
        arbiter.expire(at: start + .seconds(9020))
        #expect(arbiter.current == nil)
    }

    @Test("Un módulo se lleva todas sus actividades")
    func endAll() {
        var arbiter = ActivityArbiter()
        arbiter.post(Activity(id: "low", module: "battery", priority: .critical, duration: nil), at: start)
        arbiter.post(Activity(id: "plugged", module: "battery", priority: .transient, duration: nil), at: start)
        arbiter.post(activity("music", .ongoing), at: start)
        arbiter.endAll(from: "battery")
        #expect(arbiter.current?.id == "music")
    }
}
