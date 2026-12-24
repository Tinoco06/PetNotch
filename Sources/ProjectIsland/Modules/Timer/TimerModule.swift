import AppKit
import IslandCore
import os
import SwiftUI

/// Una cuenta atrás que se ve en el notch mientras corre. Vive en memoria: al cerrar la app se pierde.
final class TimerModule: IslandModule {
    static let descriptor = ModuleDescriptor(id: "timer", name: String(localized: "Timer"))
    private static let running = "timer.running", done = "timer.done"

    /// Lo que suena al terminar. Solo cambia en las pruebas.
    var chime: () -> Void = { NSSound(named: "Glass")?.play() }
    let model = TimerModel()

    private let log = Logger(category: "timer")
    private let context: ModuleContext
    private lazy var alarm = Alarm { [weak self] in self?.finish() }

    init(context: ModuleContext) {
        self.context = context
    }

    func start() {
        model.change = { [weak self] in self?.apply($0) }
    }

    func stop() {
        apply { countdown, _ in countdown.cancel() }
    }

    private func apply(_ change: (inout Countdown, Countdown.Instant) -> Void) {
        let old = model.countdown
        change(&model.countdown, .now)
        let new = model.countdown
        guard new != old else { return }
        alarm.set(new.end)
        guard (old.state == .idle) != (new.state == .idle) else { return }
        if new.state == .idle {
            context.end(Self.running)
            context.tellPet(.quietTime(false))
            log.notice("temporizador cancelado")
        } else {
            context.end(Self.done)
            context.post(Activity(id: Self.running, module: Self.descriptor.id, priority: .ongoing, duration: nil))
            context.tellPet(.quietTime(true))
            log.notice("temporizador en marcha")
        }
    }

    private func finish() {
        model.countdown.cancel()
        // En este orden: al revés, la isla se cerraría un instante entre uno y otro.
        context.post(Activity(id: Self.done, module: Self.descriptor.id, priority: .critical, duration: .seconds(15)))
        context.end(Self.running)
        chime()
        context.tellPet(.quietTime(false))
        context.tellPet(.celebrate)
        log.notice("temporizador terminado")
    }

    func compactView(for activity: Activity) -> CompactView {
        let isDone = activity.id == Self.done
        return CompactView {
            TimerIcon(model: model, isDone: isDone)
        } trailing: {
            TimerWing(model: model, isDone: isDone)
        }
    }

    // Sin dato en el vistazo: mientras corre, el tiempo ya está en el ala.
    var panel: AnyView? { AnyView(TimerPanel(model: model)) }
}

@Observable
final class TimerModel {
    var countdown = Countdown()

    /// Lo pone el módulo, que es quien avisa y programa el final.
    @ObservationIgnored var change: ((inout Countdown, Countdown.Instant) -> Void) -> Void = { _ in }
}
