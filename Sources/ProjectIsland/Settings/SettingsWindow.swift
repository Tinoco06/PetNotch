import AppKit
import SwiftUI

/// La ventana de Ajustes. Se crea al abrirla y se suelta al cerrarla.
///
/// Mientras está abierta la app aparece en el Dock, como cualquier otra. Es el único momento en que
/// puede tomar el foco.
final class SettingsWindow: NSObject, NSWindowDelegate {
    private let content: () -> SettingsContent
    private let closed: () -> Void
    private(set) var window: NSWindow?

    init(content: @escaping () -> SettingsContent, closed: @escaping () -> Void) {
        self.content = content
        self.closed = closed
    }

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
        closed()
    }

    private func make() -> NSWindow {
        let window = NSWindow(contentViewController: Self.tabs(content()))
        window.title = String(localized: "PetNotch Settings")
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        return window
    }

    /// Las pestañas de siempre en macOS, arriba y con su icono.
    static func tabs(_ content: SettingsContent) -> NSTabViewController {
        let tabs = SettingsTabs()
        tabs.tabStyle = .toolbar
        for tab in SettingsTab.allCases {
            let page = NSHostingController(rootView: AnyView(content.view(for: tab)))
            // Para enterarse de que ha crecido o encogido.
            page.sizingOptions = .preferredContentSize
            let item = NSTabViewItem(viewController: page)
            item.label = tab.name
            item.image = NSImage(systemSymbolName: tab.symbol, accessibilityDescription: nil)
            tabs.addTabViewItem(item)
        }
        return tabs
    }
}

/// Ajusta la ventana a cada pestaña, y también cuando cambia lo que hay dentro.
private final class SettingsTabs: NSTabViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        // Pondría el nombre de la pestaña como título.
        canPropagateSelectedChildViewControllerTitle = false
        transitionOptions = []
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        fit(animated: false)
    }

    override func tabView(_ tabView: NSTabView, didSelect item: NSTabViewItem?) {
        super.tabView(tabView, didSelect: item)
        fit(animated: true)
    }

    override func preferredContentSizeDidChange(for controller: NSViewController) {
        super.preferredContentSizeDidChange(for: controller)
        fit(animated: true)
    }

    private func fit(animated: Bool) {
        guard let window = view.window, tabViewItems.indices.contains(selectedTabViewItemIndex),
              let page = tabViewItems[selectedTabViewItemIndex].viewController?.view
        else { return }
        var frame = window.frameRect(forContentRect: CGRect(origin: .zero, size: page.fittingSize))
        // La barra de título se queda donde está.
        frame.origin = CGPoint(x: window.frame.minX, y: window.frame.maxY - frame.height)
        guard frame != window.frame else { return }
        window.setFrame(frame, display: true, animate: animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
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
