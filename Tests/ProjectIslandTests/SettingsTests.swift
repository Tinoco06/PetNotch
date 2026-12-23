import AppKit
@testable import ProjectIsland
import SwiftUI
import Testing

@Suite("Ventana de Ajustes")
struct SettingsTests {
    private let settings = SettingsStore(defaults: MemoryDefaults())

    private func makeView() -> SettingsView {
        let modules = ModuleRegistry(
            settings: settings, context: ModuleContext(post: { _ in }, end: { _ in }), endAll: { _ in }
        )
        let island = IslandController(isOnActiveSpace: { _ in true })
        return SettingsView(
            island: IslandHost(settings: settings, island: island, modules: modules), modules: modules,
            pet: PetHost(settings: settings, breeds: PetAssetManager.breeds(in: petFolder)),
            fullScreen: FullScreenOption(settings: settings) { _ in }, login: LoginItem()
        )
    }

    @Test("Cabe entera, sin barras de desplazamiento")
    func size() {
        let controller = NSHostingController(rootView: makeView())
        let size = controller.view.fittingSize
        #expect(size.width == 460)
        #expect((500...900).contains(size.height))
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
