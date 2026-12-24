import IslandCore
import os
import SwiftUI

/// Avisa al conectar o quitar el cargador y cuando queda poca batería.
final class BatteryModule: IslandModule {
    static let descriptor = ModuleDescriptor(id: "battery", name: String(localized: "Battery"))

    private let log = Logger(category: "battery")
    private let context: ModuleContext
    private let model = BatteryModel()
    private var alerts = BatteryAlerts()
    private lazy var monitor = BatteryMonitor { [weak self] in self?.refresh() }

    init(context: ModuleContext) {
        self.context = context
    }

    func start() throws {
        guard BatteryReading.current != nil else { throw ModuleError(String(localized: "This Mac has no battery.")) }
        try monitor.start()
        refresh()
    }

    func stop() {
        monitor.stop()
    }

    private func refresh() {
        if let reading = BatteryReading.current { show(reading) }
    }

    /// También lo usa la demo, para enseñar un cambio sin esperar a que ocurra.
    func show(_ reading: BatteryReading) {
        if reading != model.reading {
            model.reading = reading
            log.info("batería al \(reading.percent) %, conectada \(reading.isPluggedIn), cargando \(reading.isCharging)")
        }
        guard let alert = alerts.update(reading) else { return }
        log.notice("aviso de batería: \("\(alert)", privacy: .public)")
        guard alert == .pluggedIn else { return context.post(alert.activity) }
        context.shine(.systemGreen) { [weak self] in
            // Puede haberse quitado antes de que llegara la luz.
            if let self, model.reading.isPluggedIn { context.post(alert.activity) }
        }
    }

    func compactView(for activity: Activity) -> CompactView {
        let isPluggedIn = model.reading.isPluggedIn
        return CompactView(tint: isPluggedIn ? .green : nil) {
            if isPluggedIn { ChargingBolt() } else { BatteryIcon(model: model) }
        } trailing: {
            BatteryPercent(model: model)
        }
    }

    var glance: AnyView? { AnyView(BatteryGlance(model: model)) }
    var panel: AnyView? { AnyView(BatteryPanel(model: model)) }
}

extension BatteryAlerts.Alert {
    var activity: Activity {
        let module = BatteryModule.descriptor.id
        return switch self {
        case .pluggedIn, .unplugged:
            // El mismo id: conectar y quitar seguido no apila dos avisos.
            Activity(id: "battery.power", module: module, priority: .transient, duration: .seconds(3))
        case .low:
            Activity(id: "battery.low", module: module, priority: .critical, duration: .seconds(4))
        }
    }
}

@Observable
final class BatteryModel {
    var reading = BatteryReading(percent: 100, isPluggedIn: false, isCharging: false, minutesLeft: nil)
}
