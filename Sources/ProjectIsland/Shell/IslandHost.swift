import Observation

/// Enciende y apaga la isla entera. Apagada no tiene ventana ni módulos: no escucha nada.
@Observable
final class IslandHost {
    private let settings: SettingsStore
    private let island: IslandController
    private let modules: ModuleRegistry

    var isEnabled: Bool {
        didSet {
            guard isEnabled != oldValue else { return }
            settings.isIslandEnabled = isEnabled
            apply()
        }
    }

    init(settings: SettingsStore, island: IslandController, modules: ModuleRegistry) {
        self.settings = settings
        self.island = island
        self.modules = modules
        isEnabled = settings.isIslandEnabled
        // Antes de que se sepa dónde está el notch: apagada no debe verse ni un instante.
        island.isEnabled = isEnabled
    }

    func start() { apply() }

    private func apply() {
        island.isEnabled = isEnabled
        isEnabled ? modules.startEnabled() : modules.stopAll()
    }
}
