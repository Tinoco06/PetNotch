import IslandCore
import os
import SwiftUI

/// Crea, enciende y apaga los módulos. Uno apagado no existe en memoria.
@Observable
final class ModuleRegistry {
    /// Para añadir un módulo, una línea aquí. El orden es el del panel abierto.
    static let available: [any IslandModule.Type] = [
        TasksModule.self,
        MusicModule.self,
        BatteryModule.self,
        RecordingModule.self,
        TimerModule.self,
        PomodoroModule.self,
        RemindersModule.self,
        CalendarModule.self,
    ]

    private let log = Logger(category: "modules")
    private let modules: [any IslandModule.Type]
    private let settings: SettingsStore
    private let context: ModuleContext
    private let endAll: (String) -> Void
    private var running: [String: any IslandModule] = [:]
    /// `false` con la isla apagada: lo que se elija se guarda para cuando se encienda.
    private var isActive = false
    /// Módulos que no pudieron arrancar y por qué.
    private(set) var failures: [String: String] = [:]

    init(
        modules: [any IslandModule.Type] = ModuleRegistry.available,
        settings: SettingsStore,
        context: ModuleContext,
        endAll: @escaping (String) -> Void
    ) {
        self.modules = modules
        self.settings = settings
        self.context = context
        self.endAll = endAll
    }

    var descriptors: [ModuleDescriptor] { modules.map { $0.descriptor } }

    func isRunning(_ id: String) -> Bool { running[id] != nil }

    /// Lo que enseñan los interruptores: si funciona o, con la isla apagada, si funcionará.
    func isOn(_ id: String) -> Bool {
        guard !isActive else { return isRunning(id) }
        return modules.first { $0.descriptor.id == id }.map { settings.isEnabled($0.descriptor) } ?? false
    }

    /// Para la demo y las pruebas.
    func module<Module: IslandModule>(_ type: Module.Type) -> Module? { running[type.descriptor.id] as? Module }

    func startEnabled() {
        isActive = true
        for module in modules where settings.isEnabled(module.descriptor) { start(module) }
    }

    func setEnabled(_ enabled: Bool, id: String) {
        guard let module = modules.first(where: { $0.descriptor.id == id }) else { return }
        settings.setEnabled(enabled, for: module.descriptor)
        guard isActive else { return }
        enabled ? start(module) : stop(id)
    }

    func stopAll() {
        isActive = false
        running.keys.forEach(stop)
    }

    // MARK: Contenido

    func compactView(for activity: Activity) -> CompactView? {
        running[activity.module]?.compactView(for: activity)
    }

    var glances: [IslandModel.Item] { items(modules, \.glance) }

    func panels(on page: PanelPage) -> [IslandModel.Item] { items(modules.filter { $0.descriptor.page == page }, \.panel) }

    /// Las que tienen algo que enseñar.
    var pages: [PanelPage] { PanelPage.allCases.filter { !panels(on: $0).isEmpty } }

    func options(of module: String) -> AnyView? { running[module]?.options }

    func page(of module: String) -> PanelPage? { modules.first { $0.descriptor.id == module }?.descriptor.page }

    private func items(_ types: [any IslandModule.Type], _ view: (any IslandModule) -> AnyView?) -> [IslandModel.Item] {
        types.compactMap { type in
            let id = type.descriptor.id
            guard let module = running[id], let view = view(module) else { return nil }
            return IslandModel.Item(id: id, view: view, rows: type.descriptor.rows)
        }
    }

    // MARK: Ciclo de vida

    private func start(_ type: any IslandModule.Type) {
        let id = type.descriptor.id
        guard running[id] == nil else { return }
        let module = type.init(context: context)
        // Antes de arrancar: puede tener algo que enseñar desde el primer momento.
        running[id] = module
        do {
            try module.start()
            failures[id] = nil
            log.notice("módulo \(id, privacy: .public) en marcha")
        } catch {
            // Un módulo que falla no afecta a los demás.
            stop(id)
            failures[id] = error.localizedDescription
            log.error("módulo \(id, privacy: .public) desactivado: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func stop(_ id: String) {
        guard let module = running.removeValue(forKey: id) else { return }
        module.stop()
        endAll(id)
        log.notice("módulo \(id, privacy: .public) apagado")
    }
}
