import AppKit
import IslandCore
@testable import ProjectIsland
import SwiftUI
import Testing

private let start = ContinuousClock.now
private func minutes(_ count: Int) -> Duration { .seconds(count * 60) }

@Suite("Cuenta atrás")
struct CountdownTests {
    @Test("En pausa no avanza, y al seguir termina más tarde")
    func pause() {
        var countdown = Countdown()
        countdown.start(for: minutes(10), at: start)
        #expect(countdown.end == start + minutes(10))
        countdown.pause(at: start + minutes(4))
        #expect(countdown.end == nil && countdown.left(at: start + minutes(60)) == minutes(6))
        countdown.resume(at: start + minutes(60))
        #expect(countdown.end == start + minutes(66))
    }

    @Test("Se puede alargar corriendo y en pausa, con un máximo de tres horas")
    func adding() {
        var countdown = Countdown()
        countdown.add(minutes(5), at: start)
        #expect(countdown.state == .idle)
        countdown.start(for: minutes(10), at: start)
        countdown.add(minutes(5), at: start + minutes(1))
        #expect(countdown.left(at: start + minutes(1)) == minutes(14))
        countdown.pause(at: start + minutes(1))
        countdown.add(minutes(5), at: start + minutes(1))
        #expect(countdown.state == .paused(left: minutes(19)))
        countdown.add(minutes(500), at: start)
        #expect(countdown.left(at: start) == minutes(180))
    }

    @Test("Nunca queda menos que nada")
    func late() {
        var countdown = Countdown()
        countdown.start(for: minutes(1), at: start)
        #expect(countdown.left(at: start + minutes(9)) == .zero)
    }

    @Test("Textos", arguments: [
        (1500, "25 min", "25:00"), (1499.5, "25 min", "25:00"), (1440, "24 min", "24:00"), (61, "2 min", "1:01"),
        (60, "1:00", "1:00"), (59.4, "1:00", "1:00"), (9, "0:09", "0:09"), (0, "0:00", "0:00"),
        (3900, "65 min", "1:05:00"), (10_800, "180 min", "3:00:00"),
    ] as [(Double, String, String)])
    func text(left: Double, coarse: String, precise: String) {
        // Restar fechas no da valores exactos.
        for error in [0, 0.001, -0.001] {
            #expect(ClockFormat(isPrecise: false).text(left + error) == coarse)
            #expect(ClockFormat(isPrecise: true).text(left + error) == precise)
        }
    }

    @Test("En el notch, 25 minutos cambian de dibujo 84 veces y no 1500")
    func changes() {
        func texts(isPrecise: Bool) -> [String] {
            let format = ClockFormat(isPrecise: isPrecise)
            return sequence(first: 1500.0) { format.nextChange(after: $0) }.map(format.text)
        }
        let coarse = texts(isPrecise: false)
        #expect(coarse.prefix(3) == ["25 min", "24 min", "23 min"] && coarse.suffix(2) == ["0:01", "0:00"])
        #expect(coarse.count == 85 && Set(coarse).count == coarse.count)
        #expect(texts(isPrecise: true).count == 1501)
    }
}

@Suite("Cronómetro")
struct StopwatchTests {
    @Test("En pausa no avanza, y al seguir no cuenta la pausa")
    func pause() {
        var stopwatch = Stopwatch()
        stopwatch.pause(at: start)
        #expect(stopwatch.state == .idle)
        stopwatch.start(at: start)
        #expect(stopwatch.reading.value(at: start + minutes(4)) == 240)
        stopwatch.pause(at: start + minutes(4))
        #expect(stopwatch.isPaused && stopwatch.reading.value(at: start + minutes(60)) == 240)
        stopwatch.resume(at: start + minutes(60))
        #expect(stopwatch.reading.value(at: start + minutes(61)) == 300)
        stopwatch.cancel()
        #expect(stopwatch.state == .idle)
    }

    @Test("Textos", arguments: [
        (0, "0:00", "0:00"), (0.9, "0:00", "0:00"), (59.5, "0:59", "0:59"), (60, "1 min", "1:00"),
        (119.9, "1 min", "1:59"), (3661, "61 min", "1:01:01"),
    ] as [(Double, String, String)])
    func text(elapsed: Double, coarse: String, precise: String) {
        for error in [0, 0.001, -0.001] {
            #expect(ClockFormat(counts: .up, isPrecise: false).text(elapsed + error) == coarse)
            #expect(ClockFormat(counts: .up, isPrecise: true).text(elapsed + error) == precise)
        }
    }

    @Test("En el notch cambia cada segundo solo durante el primer minuto")
    func changes() {
        let format = ClockFormat(counts: .up, isPrecise: false)
        let values = Array(sequence(first: 0.0) { format.nextChange(after: $0) }.prefix(63))
        #expect(values.suffix(4) == [59, 60, 120, 180])
        #expect(Set(values.map(format.text)).count == values.count)
    }

    @Test("El instante de un valor es el que lo marca")
    func instants() {
        #expect(ClockReading.since(start).instant(of: 60) == start + minutes(1))
        #expect(ClockReading.until(start + minutes(5)).instant(of: 60) == start + minutes(4))
        #expect(ClockReading.still(minutes(1)).instant(of: 60) == nil)
    }
}

@Suite("Módulo del temporizador")
final class TimerModuleTests {
    private var log: [String] = []
    private lazy var module: TimerModule = {
        let module = TimerModule(context: ModuleContext(
            post: { [unowned self] in log.append("post \($0.id)") }, end: { [unowned self] in log.append("end \($0)") },
            tellPet: { [unowned self] in log.append("\($0)") }
        ))
        module.chime = { [unowned self] in log.append("chime") }
        module.start()
        return module
    }()

    @Test("Al terminar avisa, suena y se lo cuenta a la mascota, una sola vez")
    func finishes() async throws {
        module.model.change { $0.countdown.start(for: .milliseconds(50), at: $1) }
        #expect(log == ["end timer.done", "post timer.running", #"quietTime(true, by: "timer")"#])
        log = []
        try await eventually { !self.log.isEmpty }
        #expect(log == ["post timer.done", "end timer.running", "chime", #"quietTime(false, by: "timer")"#, "celebrate"])
        #expect(module.model.clocks.countdown.state == .idle)
    }

    @Test("En pausa sigue en el notch y no termina, y cancelarlo no celebra nada")
    func pauseAndCancel() async throws {
        module.model.change { $0.countdown.start(for: .milliseconds(80), at: $1) }
        module.model.change { $0.countdown.pause(at: $1) }
        log = []
        try await Task.sleep(for: .milliseconds(200))
        #expect(log.isEmpty && module.model.clocks.countdown.state != .idle)
        module.model.change { clocks, _ in clocks.cancel() }
        #expect(log == ["end timer.running", #"quietTime(false, by: "timer")"#])
    }

    @Test("El cronómetro se ve en el notch, no termina solo y no celebra nada")
    func stopwatch() throws {
        module.model.change { $0.stopwatch.start(at: $1) }
        #expect(log == ["end timer.done", "post timer.running", #"quietTime(true, by: "timer")"#])
        log = []
        module.model.change { $0.stopwatch.pause(at: $1) }
        module.model.change { $0.stopwatch.resume(at: $1) }
        #expect(log.isEmpty && module.model.clocks.isStopwatch)
        module.model.change { clocks, _ in clocks.cancel() }
        #expect(log == ["end timer.running", #"quietTime(false, by: "timer")"#])
    }

    @Test("Apagar el módulo lo cancela")
    func stopping() async throws {
        module.model.change { $0.countdown.start(for: .milliseconds(50), at: $1) }
        log = []
        module.stop()
        try await Task.sleep(for: .milliseconds(150))
        #expect(log == ["end timer.running", #"quietTime(false, by: "timer")"#])
    }
}

@Suite("El temporizador en la isla")
struct TimerIslandTests {
    private let island = IslandController(sight: { _ in .clear })
    private let modules: ModuleRegistry

    init() throws {
        let island = island
        modules = ModuleRegistry(
            settings: SettingsStore(defaults: MemoryDefaults()),
            context: ModuleContext(post: { island.post($0) }, end: { island.end($0) }), endAll: { island.endAll(module: $0) }
        )
        island.modules = modules
        island.followsPointer = false
        island.update(try farAway(), isDisplayAwake: true)
        modules.startEnabled()
        modules.module(TimerModule.self)?.chime = {}
    }

    @Test("Se queda en las alas mientras corre, y otro aviso solo lo tapa un rato")
    func ongoing() throws {
        defer { modules.stopAll() }
        let timer = try #require(modules.module(TimerModule.self))
        #expect(island.model.phase == .idle)
        timer.model.change { $0.countdown.start(for: .seconds(600), at: $1) }
        #expect(island.model.phase == .compact)
        island.post(BatteryAlerts.Alert.pluggedIn.activity)
        island.end("battery.power")
        guard case .compact("timer.running", _) = island.model.content else { Issue.record("Debería verse el temporizador"); return }
        modules.setEnabled(false, id: "timer")
        #expect(island.model.phase == .idle)
    }

    @Test("Las tarjetas se reparten el sitio, midan lo que midan y sea cual sea el notch", arguments: [22, 33, 38] as [CGFloat])
    func cardHeights(notch: CGFloat) {
        for total in 1...4 {
            let one = DesignTokens.cardHeight(rows: 1, of: total, below: notch), all = DesignTokens.cardHeight(rows: total, of: total, below: notch)
            #expect(abs(one * CGFloat(total) + DesignTokens.cardSpacing * CGFloat(total - 1) - all) < 0.001)
            #expect(abs(notch + DesignTokens.panelTop + all + DesignTokens.panelPadding - DesignTokens.expandedHeight(rows: total)) < 0.001)
        }
        // Caben dos líneas de texto y los botones.
        #expect(DesignTokens.cardHeight(rows: 1, of: 1, below: notch) > 40)
    }

    @Test("El panel mide lo que sus tarjetas y cabe en la ventana, con sombra y rebote")
    func panelHeight() {
        defer { modules.stopAll() }
        #expect(DesignTokens.expandedHeight(rows: 2) == DesignTokens.island.expandedSize.height)
        for page in PanelPage.allCases {
            let rows = ModuleRegistry.available.filter { $0.descriptor.page == page }.reduce(0) { $0 + $1.descriptor.rows }
            #expect(DesignTokens.expandedHeight(rows: rows) + 34 <= DesignTokens.panelSize.height)
        }
        island.send(.click)
        island.model.onPage(.focus)
        #expect(island.model.layout.frame.height == DesignTokens.expandedHeight(rows: 3))
        island.send(.dismiss)
        modules.setEnabled(false, id: "timer")
        island.send(.click)
        #expect(island.model.layout.frame.height == DesignTokens.expandedHeight(rows: 2))
        // Una tarjeta alta cuenta por lo que ocupa.
        island.model.onPage(.calendar)
        #expect(island.model.layout.frame.height == DesignTokens.expandedHeight(rows: 3))
    }
}

@Suite("Clics en el temporizador")
struct TimerClickTests {
    private let model = IslandModel(), timer = TimerModel(), panel = OverlayPanel(level: .island)

    init() throws {
        let timer = timer
        timer.change = { $0(&timer.clocks, .now) }
        let content = IslandHostingView(rootView: IslandView(model: model, showsGuides: false))
        content.sizingOptions = []
        content.safeAreaRegions = []
        panel.contentView = content
        panel.setFrame(try farAway().panelFrame(size: DesignTokens.panelSize), display: true)
        panel.orderFrontRegardless()
        model.notch = CGRect(x: 148, y: 0, width: 184, height: 33)
        var metrics = DesignTokens.island
        metrics.expandedSize.height = DesignTokens.expandedHeight(rows: 1)
        model.phase = .expanded
        model.content = .expanded([.init(id: "timer", view: AnyView(TimerPanel(model: timer)))])
        model.layout = IslandLayout(phase: .expanded, notch: model.notch, wings: .none, trailingGap: 264, metrics: metrics)
        panel.contentView?.layoutSubtreeIfNeeded()
    }

    @Test("La cuenta avanza en pantalla, y en pausa se queda quieta")
    func ticking() async throws {
        // Lo que tarda como mucho en cambiar el icono, que también es un cambio de dibujo.
        let transition = Duration.milliseconds(1200)
        timer.clocks.countdown.start(for: .seconds(100), at: .now)
        try await Task.sleep(for: transition)
        func picture() throws -> Data {
            let view = try #require(panel.contentView)
            view.layoutSubtreeIfNeeded()
            let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: bitmap)
            return try #require(bitmap.tiffRepresentation)
        }
        var last = try picture()
        for _ in 1...2 {
            let before = last
            try await eventually { (try? picture()) != before }
            last = try picture()
        }
        timer.clocks.countdown.pause(at: .now)
        try await Task.sleep(for: transition)
        let paused = try picture()
        try await Task.sleep(for: .milliseconds(1200))
        #expect(try picture() == paused)
    }

    /// Pulsa de izquierda a derecha hasta que algo cambie, y dice dónde.
    private func pressUntilChange(from x: CGFloat) throws -> CGFloat {
        let old = timer.clocks
        for x in stride(from: x, to: 420, by: 4) {
            try press(CGPoint(x: x, y: 62), in: panel)
            if timer.clocks != old { return x }
        }
        Issue.record("Ningún botón responde")
        return x
    }

    @Test("Empieza, se alarga, se pausa, sigue y se cancela con el ratón")
    func buttons() async throws {
        _ = try pressUntilChange(from: 80)
        #expect((299...300).contains(timer.clocks.countdown.left(at: .now) / .seconds(1)))
        // La tarjeta cambia de botones en el siguiente turno.
        try await Task.sleep(for: .milliseconds(100))
        panel.contentView?.layoutSubtreeIfNeeded()
        let add = try pressUntilChange(from: 200)
        #expect(timer.clocks.countdown.left(at: .now) > .seconds(590))
        let pause = try pressUntilChange(from: add + 60)
        #expect(timer.clocks.countdown.end == nil && timer.clocks.countdown.state != .idle)
        try await Task.sleep(for: .milliseconds(100))
        panel.contentView?.layoutSubtreeIfNeeded()
        try press(CGPoint(x: pause + 2, y: 62), in: panel)
        #expect(timer.clocks.countdown.end != nil)
        try await Task.sleep(for: .milliseconds(100))
        panel.contentView?.layoutSubtreeIfNeeded()
        _ = try pressUntilChange(from: pause + 38)
        #expect(timer.clocks.countdown.state == .idle)
    }
}
