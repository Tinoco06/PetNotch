import AppKit
import PetCore

/// Opciones de la mascota. Salen en el menú de la app y al hacer clic derecho sobre ella.
enum PetMenu {
    static func contextual(for host: PetHost) -> NSMenu {
        let menu = NSMenu()
        items(for: host).forEach(menu.addItem)
        return menu
    }

    static func items(for host: PetHost) -> [NSMenuItem] {
        let toggle = NSMenuItem(host.name, isOn: host.isEnabled) { host.isEnabled.toggle() }
        if let failure = host.failure {
            toggle.subtitle = failure
            toggle.state = .mixed
        }
        guard host.isEnabled else { return [toggle] }

        let breed = submenu("Elegir mascota", host.breeds.map { breed in
            NSMenuItem(breed.name, isOn: breed == host.breed) { host.breed = breed }
        })
        let activity = submenu("Actividad", PetActivity.allCases.map { choice in
            NSMenuItem(choice.title, isOn: choice == host.activity) { host.activity = choice }
        })
        let away = host.isAway
            ? NSMenuItem("Mostrar a \(host.name)") { host.show() }
            : NSMenuItem("Ocultar 1 hora") { host.hide() }
        return [toggle, breed, activity, away]
    }

    private static func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let menu = NSMenu()
        items.forEach(menu.addItem)
        item.submenu = menu
        return item
    }
}

extension PetActivity {
    var title: String {
        switch self {
        case .quiet: "Tranquilo"
        case .normal: "Normal"
        case .active: "Activo"
        }
    }
}
