import Observation

/// Si la isla y la mascota se ven también sobre apps a pantalla completa. Vale para las dos.
@Observable
final class FullScreenOption {
    private let settings: SettingsStore
    private let apply: (Bool) -> Void

    var isOn: Bool {
        didSet {
            guard isOn != oldValue else { return }
            settings.showsInFullScreen = isOn
            apply(isOn)
        }
    }

    init(settings: SettingsStore, apply: @escaping (Bool) -> Void) {
        self.settings = settings
        self.apply = apply
        isOn = settings.showsInFullScreen
        apply(isOn)
    }
}
