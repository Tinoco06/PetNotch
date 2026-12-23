import Foundation
import IOKit.ps

struct BatteryReading: Equatable {
    /// De 0 a 100.
    var percent: Int
    var isPluggedIn: Bool
    var isCharging: Bool
    /// Hasta vaciarse o hasta llenarse. `nil` mientras macOS lo calcula.
    var minutesLeft: Int?
}

extension BatteryReading {
    /// `nil` si la descripción no es de la batería del Mac.
    init?(powerSource: [String: Any]) {
        guard powerSource[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
              let capacity = powerSource[kIOPSCurrentCapacityKey] as? Int,
              let maximum = powerSource[kIOPSMaxCapacityKey] as? Int, maximum > 0
        else { return nil }

        percent = min(max(capacity * 100 / maximum, 0), 100)
        isPluggedIn = powerSource[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
        isCharging = powerSource[kIOPSIsChargingKey] as? Bool ?? false
        let minutes = powerSource[isPluggedIn ? kIOPSTimeToFullChargeKey : kIOPSTimeToEmptyKey] as? Int
        minutesLeft = minutes.flatMap { $0 > 0 ? $0 : nil }
    }

    /// Lo que informa macOS ahora mismo. `nil` si el Mac no tiene batería.
    static var current: BatteryReading? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as [CFTypeRef]?
        else { return nil }
        return sources.lazy
            .compactMap { IOPSGetPowerSourceDescription(info, $0)?.takeUnretainedValue() as? [String: Any] }
            .compactMap(BatteryReading.init(powerSource:))
            .first
    }
}

/// Avisa cuando cambia la batería o el cargador. macOS envía el aviso: no hay sondeo.
final class BatteryMonitor {
    private let onChange: () -> Void
    private var source: CFRunLoopSource?

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
    }

    func start() throws {
        guard source == nil else { return }
        // El aviso llega al run loop principal, donde se registra. `stop()` lo retira antes de
        // que este objeto desaparezca, así que la referencia sin retener siempre es válida.
        let context = Unmanaged.passUnretained(self).toOpaque()
        let created = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let monitor = Unmanaged<BatteryMonitor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.onChange() }
        }, context)
        guard let source = created?.takeRetainedValue() else {
            throw ModuleError(String(localized: "macOS doesn’t allow following the battery."))
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        self.source = source
    }

    func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        source = nil
    }
}
