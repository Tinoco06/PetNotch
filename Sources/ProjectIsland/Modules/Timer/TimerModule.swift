import AppKit
import IslandCore
import os
import SwiftUI

/// Una cuenta atrás o un cronómetro, que se ven en el notch mientras corren. Viven en memoria: al cerrar la app se pierden.
final class TimerModule: IslandModule {
    static let descriptor = ModuleDescriptor(id: "timer", name: String(localized: "Timer"), page: .focus)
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
        apply { clocks, _ in clocks.cancel() }
    }

    private func apply(_ change: TimerModel.Change) {
        let old = model.clocks
        change(&model.clocks, .now)
        let new = model.clocks
        guard new != old else { return }
        alarm.set(new.countdown.end)
        guard old.isIdle != new.isIdle else { return }
        if new.isIdle {
            context.end(Self.running)
            context.tellPet(.quietTime(false, by: Self.descriptor.id))
            log.notice("temporizador cancelado")
        } else {
            context.end(Self.done)
            context.post(Activity(id: Self.running, module: Self.descriptor.id, priority: .ongoing, duration: nil))
            context.tellPet(.quietTime(true, by: Self.descriptor.id))
            log.notice("temporizador en marcha")
        }
    }

    private func finish() {
        model.clocks.cancel()
        // En este orden: al revés, la isla se cerraría un instante entre uno y otro.
        context.post(Activity(id: Self.done, module: Self.descriptor.id, priority: .critical, duration: .seconds(15), waitsToBeSeen: true))
        context.end(Self.running)
        chime()
        context.tellPet(.quietTime(false, by: Self.descriptor.id))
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

/// Los dos relojes. Comparten sitio en el notch, así que solo corre uno.
struct TimerClocks: Equatable {
    var countdown = Countdown()
    var stopwatch = Stopwatch()

    var isStopwatch: Bool { stopwatch.state != .idle }
    var isIdle: Bool { self == TimerClocks() }

    mutating func cancel() { self = TimerClocks() }
}

@Observable
final class TimerModel {
    typealias Change = (inout TimerClocks, ContinuousClock.Instant) -> Void

    var clocks = TimerClocks()

    /// Lo pone el módulo, que es quien avisa y programa el final.
    @ObservationIgnored var change: (Change) -> Void = { _ in }
}
