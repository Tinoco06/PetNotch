import AppKit
import IslandCore
import os
import SwiftUI

/// Recordatorios escritos en el propio notch. Se guardan en este Mac y sobreviven a cerrar la app.
///
/// No usa la app Recordatorios de macOS: leerla exigiría un permiso.
final class RemindersModule: NSObject, IslandModule {
    static let descriptor = ModuleDescriptor(id: "reminders", name: String(localized: "Reminders"), page: .focus)
    private static let due = "reminders.due", key = "reminders.list"

    /// Lo que suena a su hora, y qué hora es. Solo cambian en las pruebas.
    var chime: () -> Void = { NSSound(named: "Ping")?.play() }
    var clock: () -> Date = { .now }
    let model = RemindersModel()

    private let log = Logger(category: "reminders")
    private let context: ModuleContext
    private lazy var alarm = Alarm { [weak self] in self?.update() }

    init(context: ModuleContext) {
        self.context = context
    }

    func start() {
        model.list = context.storage.value(ReminderList.self, for: Self.key) ?? ReminderList()
        model.change = { [weak self] change in
            guard let self else { return }
            change(&model.list)
            update()
        }
        model.edit = { [weak self] in $0 ? self?.startEditing() : self?.stopEditing() }
        // La hora de la pared puede cambiar sin que pase el tiempo.
        for name in [Notification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.addObserver(self, selector: #selector(clockChanged), name: name, object: nil)
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(clockChanged), name: NSWorkspace.didWakeNotification, object: nil
        )
        // Pudo tocar alguno con la app cerrada.
        update()
    }

    func stop() {
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        alarm.set(nil)
        if model.isEditing { stopEditing() }
    }

    @objc private func clockChanged() { update() }

    /// Hace sonar los que tocan, guarda y espera al siguiente.
    private func update() {
        let now = clock()
        let due = model.list.takeDue(at: now)
        context.storage.save(model.list, for: Self.key)
        if !due.isEmpty {
            // Con el mismo id: si suenan varios seguidos, se enseña el último y cuántos más hay.
            context.post(Activity(
                id: Self.due, module: Self.descriptor.id, priority: .critical, duration: .seconds(20), waitsToBeSeen: true
            ))
            chime()
            context.tellPet(.startle)
            // Sin el texto: es del usuario.
            log.notice("recordatorios: suenan \(due.count)")
        }
        if model.list.rung.isEmpty { context.end(Self.due) }
        alarm.set(model.list.upcoming.first.map { .now + .seconds(max(0, $0.date().timeIntervalSince(now))) })
    }

    // MARK: Escribir

    private func startEditing() {
        guard !model.isEditing else { return }
        model.isEditing = true
        // Si se va a otra ventana, lo escrito se queda para cuando vuelva.
        context.keyboard.take { [weak self] in self?.model.isEditing = false }
    }

    private func stopEditing() {
        model.isEditing = false
        context.keyboard.giveBack()
    }

    func compactView(for activity: Activity) -> CompactView {
        CompactView(tint: .yellow) { ReminderLine(list: model.list) }
    }

    var panel: AnyView? { AnyView(RemindersPanel(model: model)) }
    var options: AnyView? { AnyView(ReminderOptions(model: model)) }
}

@Observable
final class RemindersModel {
    var list = ReminderList()
    var isEditing = false
    /// Lo que se está escribiendo.
    var draft = ""

    /// Los pone el módulo, que es quien guarda, espera y pide el teclado.
    @ObservationIgnored var change: ((inout ReminderList) -> Void) -> Void = { _ in }
    @ObservationIgnored var edit: (Bool) -> Void = { _ in }

    /// Guarda lo escrito. Sin una hora no puede: devuelve `false`.
    @discardableResult
    func submit(at chosen: Date? = nil, now: Date = .now) -> Bool {
        let phrase = ReminderPhrase(draft, now: now)
        guard let date = chosen ?? phrase.date, !list.isFull else { return false }
        let text = phrase.text.isEmpty ? String(localized: "Reminder") : phrase.text
        change { $0.add(Reminder(text: text, date: date, repetition: phrase.repetition)) }
        draft = ""
        edit(false)
        return true
    }
}
