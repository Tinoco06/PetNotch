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

        let breed = submenu(String(localized: "Choose pet"), host.breeds.map { breed in
            NSMenuItem(breed.name, isOn: breed == host.breed) { host.breed = breed }
        })
        let activity = submenu(String(localized: "Activity"), PetActivity.allCases.map { choice in
            NSMenuItem(choice.title, isOn: choice == host.activity) { host.activity = choice }
        })
        let away = host.isAway
            ? NSMenuItem(String(localized: "Show \(host.name)")) { host.show() }
            : NSMenuItem(String(localized: "Hide for 1 hour")) { host.hide() }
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
        case .quiet: String(localized: "Quiet")
        case .normal: String(localized: "Normal")
        case .active: String(localized: "Active")
        }
    }
}
