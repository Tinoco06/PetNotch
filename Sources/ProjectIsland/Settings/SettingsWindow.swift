import AppKit
import SwiftUI

/// La ventana de Ajustes. Se crea al abrirla y se suelta al cerrarla.
///
/// Mientras está abierta la app aparece en el Dock, como cualquier otra. Es el único momento en que
/// puede tomar el foco.
final class SettingsWindow: NSObject, NSWindowDelegate {
    private let makeView: () -> SettingsView
    private(set) var window: NSWindow?

    init(makeView: @escaping () -> SettingsView) { self.makeView = makeView }

    func show() {
        let window = window ?? make()
        self.window = window
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
        NSApp.setActivationPolicy(.accessory)
    }

    private func make() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: makeView()))
        window.title = String(localized: "PetNotch Settings")
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        return window
    }
}

/// Lo mínimo para que funcionen Comando + W y Comando + Q con Ajustes abierta.
enum MainMenu {
    static func make() -> NSMenu {
        let app = NSMenu()
        app.addItem(withTitle: String(localized: "Close"), action: #selector(NSWindow.performClose), keyEquivalent: "w")
        app.addItem(withTitle: String(localized: "Quit PetNotch"), action: #selector(NSApplication.terminate), keyEquivalent: "q")
        let item = NSMenuItem()
        item.submenu = app
        let menu = NSMenu()
        menu.addItem(item)
        return menu
    }
}
