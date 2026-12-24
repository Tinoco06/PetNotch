import AppKit
import IslandCore
import os
import SwiftUI

/// Cuenta en el notch cuándo termina, falla o espera una tarea de otra app. Quien avisa es la propia
/// tarea, con `NotifyCommand`: aquí no se vigila nada.
final class TasksModule: NSObject, IslandModule {
    static let descriptor = ModuleDescriptor(id: "tasks", name: String(localized: "Task alerts"))

    let model = TasksModel()

    private let log = Logger(category: "tasks")
    private let context: ModuleContext

    init(context: ModuleContext) {
        self.context = context
    }

    func start() {
        // Sin `deliverImmediately`, macOS los guarda hasta que la app esté activa, que es nunca.
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(received), name: TaskNotice.notification, object: nil,
            suspensionBehavior: .deliverImmediately
        )
    }

    func stop() {
        DistributedNotificationCenter.default().removeObserver(self)
        model.inbox.clear()
    }

    @objc private func received(_ notification: Notification) {
        TaskNotice(userInfo: notification.userInfo).map(show)
    }

    func show(_ notice: TaskNotice) {
        model.inbox.add(notice, at: .now)
        // Sin el nombre: es de un proyecto del usuario.
        log.notice("aviso de tarea: \(notice.kind.rawValue, privacy: .public)")
        context.post(notice.activity)
        context.tellPet(notice.kind == .done ? .celebrate : .startle)
    }

    func compactView(for activity: Activity) -> CompactView {
        // El más reciente de esa clase: es el que ha publicado la actividad.
        let notice = model.inbox.entries.first { $0.notice.activity.id == activity.id }?.notice
        return CompactView(tint: notice?.kind.color) { TaskLine(notice: notice) }
    }

    var panel: AnyView? { model.inbox.entries.isEmpty ? nil : AnyView(TasksPanel(model: model)) }
}

extension TaskNotice {
    /// Una por clase: que un proyecto termine no debe tapar a otro que espera.
    var activity: Activity {
        Activity(
            id: "tasks.\(kind.rawValue)", module: TasksModule.descriptor.id,
            priority: kind == .waiting ? .critical : .transient, duration: .seconds(kind == .waiting ? 10 : 6)
        )
    }
}

/// Los últimos avisos, uno por tarea. Se ven en el panel hasta que se quitan o se quedan viejos.
struct TaskInbox {
    typealias Instant = ContinuousClock.Instant

    struct Entry: Equatable {
        let notice: TaskNotice
        let date: Instant
    }

    static let limit = 5

    /// El más reciente, primero.
    private(set) var entries: [Entry] = []

    mutating func add(_ notice: TaskNotice, at now: Instant) {
        entries.removeAll { $0.notice.name == notice.name }
        entries = Array(([Entry(notice: notice, date: now)] + entries).prefix(Self.limit))
    }

    mutating func clear() { entries = [] }
}

@Observable
final class TasksModel {
    var inbox = TaskInbox()

    /// Lleva a la app de la tarea, si sigue abierta. Solo cambia en las pruebas.
    @ObservationIgnored var open: (String) -> Void = { app in
        guard let url = NSRunningApplication.runningApplications(withBundleIdentifier: app).first?.bundleURL else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: .init())
    }
}
