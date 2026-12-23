import AppKit
import os

/// Icono de la barra de menús: lo más usado, a mano. Todo lo demás está en Ajustes.
final class StatusMenu: NSObject, NSMenuDelegate {
    private let log = Logger(category: "app")
    private let island: IslandHost
    private let modules: ModuleRegistry
    private let pet: PetHost
    private let openSettings: () -> Void
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    init(island: IslandHost, modules: ModuleRegistry, pet: PetHost, openSettings: @escaping () -> Void) {
        self.island = island
        self.modules = modules
        self.pet = pet
        self.openSettings = openSettings
        super.init()
        if let icon = NSImage(named: "MenuBarIconTemplate") {
            icon.accessibilityDescription = "PetNotch"
            item.button?.image = icon
        } else {
            // Sin icono no habría forma de salir de la app.
            log.error("Falta MenuBarIconTemplate en Contents/Resources")
            item.length = NSStatusItem.variableLength
            item.button?.title = "PetNotch"
        }
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
    }

    /// Se rehace al abrirlo: así siempre refleja el estado real.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(.sectionHeader(title: String(localized: "Island")))
        menu.addItem(NSMenuItem(String(localized: "Dynamic island"), isOn: island.isEnabled) { [island] in island.isEnabled.toggle() })
        for module in modules.descriptors where island.isEnabled {
            let isRunning = modules.isRunning(module.id)
            let entry = NSMenuItem(module.name, isOn: isRunning) { [modules] in
                modules.setEnabled(!isRunning, id: module.id)
            }
            entry.indentationLevel = 1
            if let failure = modules.failures[module.id] {
                entry.subtitle = failure
                entry.state = .mixed
            }
            menu.addItem(entry)
        }
        menu.addItem(.sectionHeader(title: String(localized: "Pet")))
        PetMenu.items(for: pet).forEach(menu.addItem)
        menu.addItem(.separator())
        let settings = NSMenuItem(String(localized: "Settings…"), run: openSettings)
        settings.keyEquivalent = ","
        menu.addItem(settings)
        menu.addItem(
            withTitle: String(localized: "Quit PetNotch"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
    }
}
