import AppKit
@testable import ProjectIsland
import SwiftUI
import Testing

@Suite("Ventana de Ajustes")
struct SettingsTests {
    private let settings = SettingsStore(defaults: MemoryDefaults())

    private func makeContent() -> (SettingsContent, ModuleRegistry) {
        let modules = ModuleRegistry(
            settings: settings, context: ModuleContext(post: { _ in }, end: { _ in }, storage: settings.moduleStorage), endAll: { _ in }
        )
        let island = IslandController(sight: { _ in .clear }), host = IslandHost(settings: settings, island: island, modules: modules)
        host.start()
        return (SettingsContent(
            island: host, modules: modules, pet: PetHost(settings: settings, breeds: PetAssetManager.breeds(in: petFolder)),
            fullScreen: FullScreenOption(settings: settings) { _ in }, login: LoginItem(),
            shortcuts: ShortcutOptions(settings: settings, hotkeys: Hotkeys { _ in })
        ), modules)
    }

    @Test("Cada pestaña cabe entera, sin barras de desplazamiento", arguments: SettingsTab.allCases)
    func size(tab: SettingsTab) throws {
        let (content, modules) = makeContent()
        defer { modules.stopAll() }
        // Lo más alta que puede ser: con todos los recordatorios que se enseñan y las tres ciudades.
        let reminders = try #require(modules.module(RemindersModule.self)), calendar = try #require(modules.module(CalendarModule.self))
        for i in 0..<20 { reminders.model.change { $0.add(Reminder(text: "\(i)", date: .now + 86_400)) } }
        for city in ["Asia/Tokyo", "Europe/Madrid", "America/Lima"] { calendar.model.add(city) }
        let size = NSHostingController(rootView: content.view(for: tab)).view.fittingSize
        #expect(size.width == 480)
        // El MacBook Air de 13" tiene 956 puntos de alto, y hay que quitar las barras y las pestañas.
        #expect((100...780).contains(size.height), "\(tab): \(size.height)")
        #expect(NSImage(systemSymbolName: tab.symbol, accessibilityDescription: nil) != nil)
    }

    @Test("La ventana tiene todas las pestañas, con su nombre y su icono")
    func tabs() {
        let (content, modules) = makeContent()
        defer { modules.stopAll() }
        let tabs = SettingsWindow.tabs(content)
        #expect(tabs.tabViewItems.map(\.label) == ["Island", "Pet", "Productivity", "Shortcuts", "General"])
        #expect(tabs.tabViewItems.allSatisfy { $0.image != nil })
    }

    @Test("La ventana mide lo que cada pestaña, y crece al añadir algo, sin mover su barra de título")
    func fitting() async throws {
        let (content, modules) = makeContent()
        defer { modules.stopAll() }
        let tabs = SettingsWindow.tabs(content), window = NSWindow(contentViewController: tabs)
        window.isReleasedWhenClosed = false
        window.setFrameOrigin(NSPoint(x: -30_000, y: 0))
        window.orderFrontRegardless()
        defer { window.close() }
        let top = window.frame.maxY
        for (index, item) in tabs.tabViewItems.enumerated() {
            tabs.selectedTabViewItemIndex = index
            let page = try #require(item.viewController?.view)
            try await eventually { abs(window.contentLayoutRect.height - page.fittingSize.height) < 1 }
            #expect(window.frame.maxY == top)
        }
        tabs.selectedTabViewItemIndex = 2
        try await eventually { window.contentLayoutRect.height > 100 }
        try await Task.sleep(for: .milliseconds(400))
        let before = window.frame.height
        try #require(modules.module(CalendarModule.self)).model.add("Asia/Tokyo")
        try await eventually { window.frame.height > before + 20 }
        #expect(window.frame.maxY == top)
    }

    @Test("Mostrar a pantalla completa vale para las dos ventanas, y viene apagado")
    func fullScreen() {
        let panels = [OverlayPanel(level: .island), OverlayPanel(level: .pet)]
        let option = FullScreenOption(settings: settings) { isOn in panels.forEach { $0.showsInFullScreen = isOn } }
        for panel in panels {
            #expect(!option.isOn && panel.collectionBehavior.contains(.fullScreenNone))
        }
        option.isOn = true
        for panel in panels {
            #expect(panel.collectionBehavior.contains([.fullScreenAuxiliary, .canJoinAllSpaces]))
            #expect(!panel.collectionBehavior.contains(.fullScreenNone))
        }
        #expect(FullScreenOption(settings: settings) { _ in }.isOn)
    }

    @Test("Los cambios se guardan y se recuerdan")
    func persistence() {
        let pet = PetHost(settings: settings)
        #expect(pet.isEnabled && pet.isAnimated && pet.activity == .normal)
        pet.isEnabled = false
        pet.isAnimated = false
        pet.activity = .quiet
        let next = PetHost(settings: settings)
        #expect(!next.isEnabled && !next.isAnimated && next.activity == .quiet)
    }
}
