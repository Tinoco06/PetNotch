#if DEBUG || MEASURE
import IslandCore
import SwiftUI

/// Enseña los estados de la isla sin cursor y sin tocar el volumen ni la batería reales.
/// `scripts/run.sh debug -Demo recorrido`
final class Demo {
    enum Mode: String {
        /// Pasa por todos los estados, cada tres segundos.
        case recorrido
        /// Se quedan fijos.
        case compacto, vistazo, abierta
        /// Abre y cierra sin parar, para medir las transiciones.
        case ciclo
    }

    private let island: IslandController
    private let modules: ModuleRegistry
    private var task: Task<Void, Never>?

    init(island: IslandController, modules: ModuleRegistry) {
        self.island = island
        self.modules = modules
    }

    func run(_ mode: Mode) {
        island.followsPointer = false
        task = Task {
            try? await Task.sleep(for: .seconds(1))
            switch mode {
            case .compacto:
                island.post(Activity(id: "volume", module: "volume", priority: .ongoing, duration: nil))
            case .vistazo:
                island.send(.pointer(inside: true))
            case .abierta:
                island.send(.click)
            case .ciclo:
                while !Task.isCancelled {
                    island.send(.click)
                    try? await Task.sleep(for: .seconds(1))
                    island.send(.dismiss)
                    try? await Task.sleep(for: .seconds(1))
                }
            case .recorrido:
                while !Task.isCancelled { await tour() }
            }
        }
    }

    private func tour() async {
        func pause(_ seconds: Double = 3) async { try? await Task.sleep(for: .seconds(seconds)) }
        let volume = modules.module(VolumeModule.self), battery = modules.module(BatteryModule.self)

        for level in stride(from: 0.2, through: 0.8, by: 0.1) {
            volume?.simulate(VolumeReading(level: level, isMuted: false))
            await pause(0.15)
        }
        await pause()
        volume?.simulate(VolumeReading(level: 0.8, isMuted: true))
        await pause()
        for (percent, plugged) in [(81, false), (81, true), (81, false), (20, false), (10, false)] {
            battery?.show(BatteryReading(percent: percent, isPluggedIn: plugged, isCharging: plugged, minutesLeft: 95))
            await pause(4.5)
        }
        island.send(.pointer(inside: true))
        await pause()
        island.send(.click)
        await pause(5)
        island.send(.dismiss)
        island.send(.pointer(inside: false))
        await pause()
    }
}
#endif
