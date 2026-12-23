import AppKit
import os

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let log = Logger(subsystem: "com.yojoalabs.projectisland", category: "app")
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = makeStatusItem()

        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        log.notice("Project Island \(version ?? "sin versión", privacy: .public) iniciada")
    }

    private func makeStatusItem() -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let icon = NSImage(named: "MenuBarIconTemplate") {
            icon.accessibilityDescription = "Project Island"
            item.button?.image = icon
        } else {
            // Sin icono no habría forma de salir de la app.
            log.error("Falta MenuBarIconTemplate en Contents/Resources")
            item.length = NSStatusItem.variableLength
            item.button?.title = "Project Island"
        }

        let menu = NSMenu()
        menu.addItem(
            withTitle: "Salir de Project Island",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        item.menu = menu
        return item
    }
}
