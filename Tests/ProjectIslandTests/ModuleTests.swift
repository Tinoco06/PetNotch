import Foundation
import IOKit.ps
import IslandCore
@testable import ProjectIsland
import SwiftUI
import Testing

// MARK: Módulos de mentira

private var log: [String] = []

private class FakeModule: IslandModule {
    class var descriptor: ModuleDescriptor { ModuleDescriptor(id: "good", name: "Bueno") }
    required init(context: ModuleContext) {}
    func start() throws { log.append("start \(Self.descriptor.id)") }
    func stop() { log.append("stop \(Self.descriptor.id)") }
    func compactView(for activity: Activity) -> CompactView { CompactView { Text("a") } trailing: { Text("b") } }
    var glance: AnyView? { nil }
    var panel: AnyView? { AnyView(Text("panel")) }
}

private final class BrokenModule: FakeModule {
    override class var descriptor: ModuleDescriptor { ModuleDescriptor(id: "broken", name: "Roto") }
    override func start() throws { throw ModuleError("No funciona en este Mac.") }
}

private final class OptionalModule: FakeModule {
    override class var descriptor: ModuleDescriptor {
        ModuleDescriptor(id: "optional", name: "Opcional", isEnabledByDefault: false)
    }
}

/// Tiene algo que contar desde el primer momento, como una canción que ya sonaba.
private class EagerModule: FakeModule {
    override class var descriptor: ModuleDescriptor { ModuleDescriptor(id: "eager", name: "Impaciente") }
    private let context: ModuleContext
    required init(context: ModuleContext) {
        self.context = context
        super.init(context: context)
    }
    override func start() throws {
        context.post(Activity(id: "eager", module: Self.descriptor.id, priority: .ongoing, duration: nil))
    }
}

private final class EagerBrokenModule: EagerModule {
    override class var descriptor: ModuleDescriptor { ModuleDescriptor(id: "eager-broken", name: "Impaciente y roto") }
    override func start() throws {
        try super.start()
        throw ModuleError("No funciona en este Mac.")
    }
}

@Suite("Registro de módulos", .serialized)
struct ModuleRegistryTests {
    private let settings = SettingsStore(defaults: MemoryDefaults())

    init() { log = [] }

    private func registry(endAll: @escaping (String) -> Void = { _ in }) -> ModuleRegistry {
        ModuleRegistry(
            modules: [FakeModule.self, BrokenModule.self, OptionalModule.self],
            settings: settings,
            context: ModuleContext(post: { _ in }, end: { _ in }),
            endAll: endAll
        )
    }

    @Test("Uno que falla se desactiva, explica por qué y no afecta al resto")
    func failure() {
        let modules = registry()
        modules.startEnabled()
        #expect(modules.isRunning("good"))
        #expect(!modules.isRunning("broken"))
        #expect(!modules.isRunning("optional"))
        #expect(modules.failures == ["broken": "No funciona en este Mac."])
        #expect(modules.panels(on: .now).map(\.id) == ["good"])
        #expect(log == ["start good", "stop broken"])
    }

    @Test("Apagar uno retira lo suyo y se recuerda")
    func toggling() {
        var ended: [String] = []
        let modules = registry { ended.append($0) }
        modules.startEnabled()
        // El que falla retira lo que hubiera llegado a publicar.
        #expect(ended == ["broken"])
        modules.setEnabled(false, id: "good")
        modules.setEnabled(true, id: "optional")
        #expect(ended == ["broken", "good"])
        #expect(modules.panels(on: .now).map(\.id) == ["optional"])
        #expect(log == ["start good", "stop broken", "stop good", "start optional"])

        let next = registry()
        next.startEnabled()
        #expect(!next.isRunning("good"))
        #expect(next.isRunning("optional"))
    }

    @Test("Lo que publica al arrancar ya se puede dibujar, y si al final falla se retira")
    func postingOnStart() {
        for (type, isDrawn) in [(EagerModule.self, true), (EagerBrokenModule.self, false)] as [(any IslandModule.Type, Bool)] {
            var posted: [Bool] = [], ended: [String] = []
            var modules: ModuleRegistry?
            modules = ModuleRegistry(
                modules: [type], settings: settings,
                context: ModuleContext(post: { posted.append(modules?.compactView(for: $0) != nil) }, end: { _ in }),
                endAll: { ended.append($0) }
            )
            modules?.startEnabled()
            #expect(posted == [true])
            #expect(modules?.isRunning(type.descriptor.id) == isDrawn)
            #expect(ended == (isDrawn ? [] : [type.descriptor.id]))
        }
    }

    @Test("Con la isla apagada no funciona ningún módulo, y lo que se elija vale al encenderla")
    func islandSwitch() throws {
        let island = IslandController(sight: { _ in .clear })
        island.followsPointer = false
        let modules = registry()
        settings.isIslandEnabled = false
        let host = IslandHost(settings: settings, island: island, modules: modules)
        island.update(try farAway(), isDisplayAwake: true)
        host.start()
        #expect(island.model.phase == .hidden)
        #expect(log.isEmpty)
        #expect(modules.isOn("good") && !modules.isOn("optional"))

        modules.setEnabled(true, id: "optional")
        #expect(!modules.isRunning("optional") && modules.isOn("optional"))
        host.isEnabled = true
        #expect(island.model.phase == .idle)
        #expect(modules.isRunning("good") && modules.isRunning("optional"))
        #expect(settings.isIslandEnabled)

        host.isEnabled = false
        #expect(island.model.phase == .hidden)
        #expect(!modules.isRunning("good") && !modules.isRunning("optional"))
        island.post(Activity(id: "x", module: "x", priority: .critical, duration: nil))
        #expect(island.model.phase == .hidden)
    }

    @Test("Los módulos de la app tienen identificadores distintos")
    func uniqueIdentifiers() {
        let ids = ModuleRegistry.available.map { $0.descriptor.id }
        #expect(Set(ids).count == ids.count)
    }
}

// MARK: Batería

private func reading(_ percent: Int, plugged: Bool = false) -> BatteryReading {
    BatteryReading(percent: percent, isPluggedIn: plugged, isCharging: plugged, minutesLeft: nil)
}

@Suite("Avisos de batería")
struct BatteryAlertsTests {
    private func alerts(for readings: [BatteryReading]) -> [BatteryAlerts.Alert?] {
        var alerts = BatteryAlerts()
        return readings.map { alerts.update($0) }
    }

    @Test("Al arrancar no avisa, ni siquiera con poca batería", arguments: [100, 20, 5])
    func launch(percent: Int) {
        #expect(alerts(for: [reading(percent), reading(percent)]) == [nil, nil])
    }

    @Test("Avisa una vez al conectar y otra al quitar el cargador")
    func charger() {
        let result = alerts(for: [
            reading(50), reading(50, plugged: true), reading(51, plugged: true), reading(51), reading(50),
        ])
        #expect(result == [nil, .pluggedIn, nil, .unplugged, nil])
    }

    @Test("Avisa al cruzar el 20 y el 10, sin repetir aunque el valor oscile")
    func thresholds() {
        let percents = [22, 21, 20, 21, 20, 19, 11, 10, 11, 10, 9, 3]
        let result = alerts(for: percents.map { reading($0) })
        #expect(result == [nil, nil, .low(20), nil, nil, nil, nil, .low(10), nil, nil, nil, nil])
    }

    @Test("Un salto que cruza los dos umbrales da un solo aviso, el más grave")
    func bothAtOnce() {
        #expect(alerts(for: [reading(30), reading(8), reading(7)]) == [nil, .low(10), nil])
    }

    @Test("Tras cargar, vuelve a avisar en la siguiente descarga")
    func rearms() {
        let result = alerts(for: [
            reading(21), reading(20), reading(20, plugged: true), reading(60, plugged: true), reading(60), reading(20),
        ])
        #expect(result == [nil, .low(20), .pluggedIn, nil, .unplugged, .low(20)])
    }

    @Test("Quitar el cargador con poca batería no da dos avisos")
    func unpluggedWhileLow() {
        let result = alerts(for: [reading(15, plugged: true), reading(15), reading(14), reading(10)])
        #expect(result == [nil, .unplugged, nil, .low(10)])
    }

    @Test("Los avisos de batería baja se imponen a los demás")
    func priorities() {
        #expect(BatteryAlerts.Alert.low(10).activity.priority == .critical)
        #expect(BatteryAlerts.Alert.pluggedIn.activity.priority == .transient)
        #expect(BatteryAlerts.Alert.pluggedIn.activity.id == BatteryAlerts.Alert.unplugged.activity.id)
    }
}

@Suite("Módulo de batería")
struct BatteryModuleTests {
    @Test("Avisa del cargador aunque la primera lectura sea la que ya suponía")
    func firstReading() {
        var posted: [Activity.ID] = []
        let module = BatteryModule(context: ModuleContext(post: { posted.append($0.id) }, end: { _ in }))
        module.show(BatteryModel().reading)
        module.show(BatteryModel().reading)
        #expect(posted.isEmpty)
        module.show(reading(100, plugged: true))
        #expect(posted == ["battery.power"])
    }

    @Test("Al conectarlo, primero sube la luz y luego sale el aviso. Al quitarlo no hay luz")
    func light() {
        var posted: [Activity.ID] = [], arrivals: [() -> Void] = []
        let module = BatteryModule(context: ModuleContext(
            post: { posted.append($0.id) }, end: { _ in }, shine: { arrivals.append($1) }
        ))
        module.show(reading(50))
        module.show(reading(50, plugged: true))
        #expect(posted.isEmpty && arrivals.count == 1)
        #expect(module.compactView(for: BatteryAlerts.Alert.pluggedIn.activity).tint != nil)
        arrivals[0]()
        #expect(posted == ["battery.power"])
        module.show(reading(50))
        #expect(posted.count == 2 && arrivals.count == 1)
        #expect(module.compactView(for: BatteryAlerts.Alert.unplugged.activity).tint == nil)

        // Se quita antes de que llegue la luz: solo vale lo último.
        module.show(reading(50, plugged: true))
        module.show(reading(50))
        #expect(posted.count == 3)
        arrivals[1]()
        #expect(posted.count == 3)
    }
}

@Suite("Lectura de la batería")
struct BatteryReadingTests {
    private let source: [String: Any] = [
        kIOPSTypeKey: kIOPSInternalBatteryType,
        kIOPSCurrentCapacityKey: 80,
        kIOPSMaxCapacityKey: 100,
        kIOPSPowerSourceStateKey: kIOPSBatteryPowerValue,
        kIOPSIsChargingKey: false,
        kIOPSTimeToEmptyKey: 853,
        kIOPSTimeToFullChargeKey: 0,
    ]

    @Test("Entiende lo que envía macOS")
    func parsing() {
        #expect(BatteryReading(powerSource: source)
            == BatteryReading(percent: 80, isPluggedIn: false, isCharging: false, minutesLeft: 853))

        let charging = source.merging([
            kIOPSPowerSourceStateKey: kIOPSACPowerValue, kIOPSIsChargingKey: true, kIOPSTimeToFullChargeKey: 95,
        ]) { $1 }
        #expect(BatteryReading(powerSource: charging)
            == BatteryReading(percent: 80, isPluggedIn: true, isCharging: true, minutesLeft: 95))
    }

    @Test("Mientras macOS calcula el tiempo, no lo inventa", arguments: [-1, 0])
    func unknownTime(minutes: Int) {
        let unknown = source.merging([kIOPSTimeToEmptyKey: minutes]) { $1 }
        #expect(BatteryReading(powerSource: unknown)?.minutesLeft == nil)
        #expect(BatteryReading(powerSource: unknown)?.status == "On battery")
    }

    @Test("Ignora lo que no es la batería del Mac o llega incompleto")
    func otherSources() {
        #expect(BatteryReading(powerSource: source.merging([kIOPSTypeKey: "UPS"]) { $1 }) == nil)
        #expect(BatteryReading(powerSource: [kIOPSTypeKey: kIOPSInternalBatteryType]) == nil)
        #expect(BatteryReading(powerSource: source.merging([kIOPSMaxCapacityKey: 0]) { $1 }) == nil)
    }

    @Test("Textos", arguments: [
        (BatteryReading(percent: 80, isPluggedIn: false, isCharging: false, minutesLeft: 850), "On battery · 14 h 10 min left"),
        (BatteryReading(percent: 80, isPluggedIn: true, isCharging: true, minutesLeft: 120), "Charging · full in 2 h"),
        (BatteryReading(percent: 80, isPluggedIn: true, isCharging: true, minutesLeft: nil), "Charging"),
        (BatteryReading(percent: 80, isPluggedIn: true, isCharging: false, minutesLeft: nil), "Plugged in, not charging"),
        (BatteryReading(percent: 100, isPluggedIn: true, isCharging: false, minutesLeft: nil), "Charged"),
        (BatteryReading(percent: 9, isPluggedIn: false, isCharging: false, minutesLeft: 45), "On battery · 45 min left"),
    ])
    func status(reading: BatteryReading, expected: String) {
        #expect(reading.status == expected)
    }

    @Test("Al pasar el cursor dice cuánto queda, y si no se sabe, nada", arguments: [
        (BatteryReading(percent: 78, isPluggedIn: false, isCharging: false, minutesLeft: 380), "78% · 6 h 20 min left"),
        (BatteryReading(percent: 78, isPluggedIn: true, isCharging: true, minutesLeft: 45), "78% · full in 45 min"),
        (BatteryReading(percent: 78, isPluggedIn: false, isCharging: false, minutesLeft: nil), nil),
    ] as [(BatteryReading, String?)])
    func summary(reading: BatteryReading, expected: String?) {
        #expect(reading.summary == expected)
    }

    @Test("El rojo solo aparece sin cargador y con poca batería")
    func lowColor() {
        #expect(reading(20).isLow)
        #expect(!reading(21).isLow)
        #expect(!reading(5, plugged: true).isLow)
    }
}

// MARK: Sistema real

@Suite("Integración con macOS")
struct SystemIntegrationTests {
    @Test("La batería se puede observar y dejar de observar")
    func battery() throws {
        let monitor = BatteryMonitor {}
        try monitor.start()
        try monitor.start()
        monitor.stop()
        monitor.stop()
        if let reading = BatteryReading.current { #expect((0...100).contains(reading.percent)) }
    }

    @Test("Porcentajes", arguments: [(0.0, "0%"), (0.454, "45%"), (0.455, "46%"), (1.0, "100%")])
    func percent(fraction: Double, expected: String) {
        #expect(Percent.text(fraction) == expected)
    }
}
