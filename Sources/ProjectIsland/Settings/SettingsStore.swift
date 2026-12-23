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

    // MARK: Módulos

    func isEnabled(_ module: ModuleDescriptor) -> Bool {
        bool(key(module), default: module.isEnabledByDefault)
    }

    func setEnabled(_ enabled: Bool, for module: ModuleDescriptor) {
        defaults.set(enabled, forKey: key(module))
    }

    private func key(_ module: ModuleDescriptor) -> String { "module.\(module.id).enabled" }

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
