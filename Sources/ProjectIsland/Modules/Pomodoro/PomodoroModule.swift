import AppKit
import IslandCore
import os
import SwiftUI

/// Trabajar por rondas. Mientras toca trabajar, activa el modo concentración.
final class PomodoroModule: IslandModule {
    static let descriptor = ModuleDescriptor(id: "pomodoro", name: String(localized: "Pomodoro"), page: .focus)
    private static let running = "pomodoro.running", done = "pomodoro.done"

    /// Lo que suena al acabar una fase. Solo cambia en las pruebas.
    var chime: () -> Void = { NSSound(named: "Glass")?.play() }
    let model = PomodoroModel()

    private let log = Logger(category: "pomodoro")
    private let context: ModuleContext
    private lazy var alarm = Alarm { [weak self] in self?.finish() }

    init(context: ModuleContext) {
        self.context = context
    }

    func start() {
        model.change = { [weak self] in self?.apply($0) }
    }

    func stop() {
        apply { pomodoro, _ in pomodoro.cancel() }
    }

    private func apply(_ change: (inout Pomodoro, Pomodoro.Instant) -> Void) {
        let old = model.pomodoro
        change(&model.pomodoro, .now)
        let new = model.pomodoro
        guard new != old else { return }
        alarm.set(new.countdown.end)
        context.holdFocusMode(new.isRunning && new.phase == .focus)
        guard new.isActive != old.isActive else { return }
        if new.isActive {
            context.end(Self.done)
            context.post(Activity(id: Self.running, module: Self.descriptor.id, priority: .ongoing, duration: nil))
        } else {
            context.end(Self.running)
        }
        context.tellPet(.quietTime(new.isActive, by: Self.descriptor.id))
        log.notice("pomodoro \(new.isActive ? "en marcha" : "parado", privacy: .public)")
    }

    private func finish() {
        model.finished = model.pomodoro.phase
        model.pomodoro.finish()
        // En este orden: al revés, la isla se cerraría un instante entre uno y otro.
        context.post(Activity(id: Self.done, module: Self.descriptor.id, priority: .critical, duration: .seconds(15), waitsToBeSeen: true))
        context.end(Self.running)
        context.holdFocusMode(false)
        chime()
        context.tellPet(.quietTime(false, by: Self.descriptor.id))
        context.tellPet(.celebrate)
        log.notice("fase del pomodoro terminada")
    }

    func compactView(for activity: Activity) -> CompactView {
        if activity.id == Self.done {
            return CompactView(tint: model.finished.next) { PomodoroDone(finished: model.finished) }
        }
        return CompactView {
            PomodoroIcon(phase: model.pomodoro.phase, isPaused: model.pomodoro.countdown.isPaused)
        } trailing: {
            PomodoroWing(model: model)
        }
    }

    var panel: AnyView? { AnyView(PomodoroPanel(model: model)) }
}

@Observable
final class PomodoroModel {
    var pomodoro = Pomodoro()
    /// La última fase que se ha completado, para el aviso.
    var finished = Pomodoro.Phase.focus

    /// Lo pone el módulo, que es quien avisa y programa el final.
    @ObservationIgnored var change: ((inout Pomodoro, Pomodoro.Instant) -> Void) -> Void = { _ in }
}
