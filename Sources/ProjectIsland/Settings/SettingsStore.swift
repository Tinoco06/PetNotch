import Foundation
import PetCore

/// Ajustes del usuario, en `UserDefaults`. También se pueden dar al abrir la app, sin
/// guardarlos: `scripts/run.sh debug -pet.enabled NO`
struct SettingsStore {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private func bool(_ key: String, default value: Bool) -> Bool {
        defaults.object(forKey: key) == nil ? value : defaults.bool(forKey: key)
    }

    // MARK: Isla

    var isIslandEnabled: Bool {
        get { bool("island.enabled", default: true) }
        nonmutating set { defaults.set(newValue, forKey: "island.enabled") }
    }

    /// La isla y la mascota, también sobre apps a pantalla completa.
    var showsInFullScreen: Bool {
        get { bool("fullscreen.visible", default: false) }
        nonmutating set { defaults.set(newValue, forKey: "fullscreen.visible") }
    }

    // MARK: Atajos

    func shortcut(for action: Hotkeys.Action) -> Shortcut? {
        (defaults.object(forKey: "shortcut.\(action.rawValue)") as? Data).flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) }
    }

    func setShortcut(_ shortcut: Shortcut?, for action: Hotkeys.Action) {
        defaults.set(shortcut.flatMap { try? JSONEncoder().encode($0) }, forKey: "shortcut.\(action.rawValue)")
    }

    // MARK: Módulos

    func isEnabled(_ module: ModuleDescriptor) -> Bool {
        bool(key(module), default: module.isEnabledByDefault)
    }

    func setEnabled(_ enabled: Bool, for module: ModuleDescriptor) {
        defaults.set(enabled, forKey: key(module))
    }

    private func key(_ module: ModuleDescriptor) -> String { "module.\(module.id).enabled" }

    /// Lo que recuerdan los módulos.
    var moduleStorage: ModuleStorage {
        ModuleStorage(
            load: { [defaults] in defaults.object(forKey: "module.\($0)") as? Data },
            save: { [defaults] in defaults.set($1, forKey: "module.\($0)") }
        )
    }

    // MARK: Mascota

    var isPetEnabled: Bool {
        get { bool("pet.enabled", default: true) }
        nonmutating set { defaults.set(newValue, forKey: "pet.enabled") }
    }

    /// Con `false`, poses fijas.
    var isPetAnimated: Bool {
        get { bool("pet.animated", default: true) }
        nonmutating set { defaults.set(newValue, forKey: "pet.animated") }
    }

    /// Cuál se ha elegido. `nil`: la primera.
    var petID: String? {
        get { defaults.string(forKey: "pet.id") }
        nonmutating set { defaults.set(newValue, forKey: "pet.id") }
    }

    var petActivity: PetActivity {
        get { defaults.string(forKey: "pet.activity").flatMap(PetActivity.init) ?? .normal }
        nonmutating set { defaults.set(newValue.rawValue, forKey: "pet.activity") }
    }
}
