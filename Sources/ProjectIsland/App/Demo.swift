#if DEBUG || MEASURE
import IslandCore
import SwiftUI

/// Enseña los estados de la isla sin cursor y sin tocar la batería real.
/// `scripts/run.sh debug -Demo recorrido`
final class Demo {
    enum Mode: String {
        /// Pasa por todos los estados, cada tres segundos.
        case recorrido
        /// Se quedan fijos.
        case compacto, vistazo, abierta
        /// Abre y cierra sin parar, para medir las transiciones.
        case ciclo
        /// Temporizador de 20 segundos: cuenta atrás, final y mascota.
        case temporizador
        /// Los tres avisos de tareas, uno tras otro.
        case tareas
        /// La luz del cargador, cada seis segundos.
        case cargador
        /// Tres canciones que no suenan, cada quince segundos: aviso, tarjeta y baile.
        case musica
        /// Lo que hace el atajo de escribir un recordatorio, tres segundos.
        case atajo
        /// Una grabación de mentira: el tiempo en el notch diez segundos y luego el aviso, bueno y malo.
        case grabacion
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
                startTimer(.seconds(25 * 60))
            case .vistazo:
                startTimer(.seconds(25 * 60))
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
            case .temporizador:
                startTimer(.seconds(20))
            case .tareas:
                for kind in [TaskNotice.Kind.waiting, .failed, .done] {
                    if let notice = TaskNotice(kind: kind, name: "PetNotch", app: nil) { modules.module(TasksModule.self)?.show(notice) }
                    try? await Task.sleep(for: .seconds(11))
                }
            case .cargador:
                while !Task.isCancelled {
                    for plugged in [false, true] {
                        modules.module(BatteryModule.self)?.show(
                            BatteryReading(percent: 78, isPluggedIn: plugged, isCharging: plugged, minutesLeft: 95)
                        )
                        try? await Task.sleep(for: .seconds(plugged ? 6 : 1))
                    }
                }
            case .musica:
                for title in ["Clair de lune", "Gymnopédie No. 1", "Nocturne in E-flat major, Op. 9, No. 2"] {
                    let track = Track(title: title, artist: "PetNotch", album: "", player: .music)
                    modules.module(MusicModule.self)?.hear((track, true), from: .music)
                    try? await Task.sleep(for: .seconds(15))
                }
                modules.module(MusicModule.self)?.hear(nil, from: .music)
            case .atajo:
                island.openFromKeyboard(on: .focus) { [modules] in modules.module(RemindersModule.self)?.model.edit(true) }
                try? await Task.sleep(for: .seconds(3))
                island.send(.dismiss)
            case .grabacion:
                let recording = modules.module(RecordingModule.self)
                for ending in [.saved(Recording(file: .moviesDirectory, length: .seconds(10))), .failed] as [ScreenRecorder.Event] {
                    recording?.hear(.started)
                    try? await Task.sleep(for: .seconds(10))
                    recording?.hear(ending)
                    try? await Task.sleep(for: .seconds(8))
                }
            case .recorrido:
                while !Task.isCancelled { await tour() }
            }
        }
    }

    private func startTimer(_ duration: Duration) {
        modules.module(TimerModule.self)?.model.change { $0.countdown.start(for: duration, at: $1) }
    }

    private func tour() async {
        func pause(_ seconds: Double = 3) async { try? await Task.sleep(for: .seconds(seconds)) }
        let battery = modules.module(BatteryModule.self)

        startTimer(.seconds(5))
        await pause(8)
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
