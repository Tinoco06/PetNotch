import AppKit
import os

/// Crea las piezas y las conecta. No contiene comportamiento.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let log = Logger(category: "app")
    private let settings = SettingsStore()
    private let island = IslandController()
    private lazy var modules = ModuleRegistry(
        settings: settings,
        context: ModuleContext(
            post: { [island] in island.post($0) }, end: { [island] in island.end($0) }, tellPet: { [pet] in pet.hear($0) },
            shine: { [island] in island.shine($0, arrived: $1) }, holdFocusMode: { [island] in island.holdFocusMode($0) },
            closePanel: { [island] in island.send(.dismiss) },
            keyboard: KeyboardAccess(take: { [island] in island.takeKeyboard(lost: $0) }, giveBack: { [island] in island.giveBackKeyboard() }),
            storage: settings.moduleStorage
        ),
        endAll: { [island] in island.endAll(module: $0) }
    )
    private lazy var islandHost = IslandHost(settings: settings, island: island, modules: modules)
    private lazy var pet = PetHost(settings: settings)
    private lazy var fullScreen = FullScreenOption(settings: settings) { [island, pet] in
        island.showsInFullScreen = $0
        pet.showsInFullScreen = $0
    }
    private let login = LoginItem()
    private lazy var shortcuts = ShortcutOptions(settings: settings, hotkeys: Hotkeys { [weak self] in self?.pressed($0) })
    private lazy var settingsWindow = SettingsWindow { [islandHost, modules, pet, fullScreen, login, shortcuts] in
        login.refresh()
        return SettingsContent(
            island: islandHost, modules: modules, pet: pet, fullScreen: fullScreen, login: login, shortcuts: shortcuts
        )
    } closed: { [shortcuts] in shortcuts.stopRecording() }
    private lazy var screenMonitor = ScreenMonitor { [island, pet] in
        island.update($0.geometry, isDisplayAwake: $0.isAwake)
        pet.update($0)
    }
    private var statusMenu: StatusMenu?

    #if DEBUG || MEASURE
    private lazy var demo = Demo(island: island, modules: modules)
    #endif

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.make()
        statusMenu = StatusMenu(island: islandHost, modules: modules, pet: pet) { [settingsWindow] in settingsWindow.show() }
        island.modules = modules
        island.onOpenChange = { [pet] in pet.setIslandOpen($0) }
        island.openSettings = { [settingsWindow] in settingsWindow.show() }
        // Antes de que haya ventanas en pantalla.
        _ = fullScreen
        _ = shortcuts
        screenMonitor.start()
        islandHost.start()

        #if DEBUG || MEASURE
        if let mode = DebugOptions.demo.flatMap(Demo.Mode.init(rawValue:)) { demo.run(mode) }
        #endif

        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        log.notice("PetNotch \(version ?? "sin versión", privacy: .public) iniciada")
    }

    private func pressed(_ action: Hotkeys.Action) {
        switch action {
        case .panel: island.toggleFromKeyboard()
        case .reminder:
            island.openFromKeyboard(on: .focus) { [modules] in modules.module(RemindersModule.self)?.model.edit(true) }
        case .focusMode: island.toggleFocusMode()
        case .recording: modules.module(RecordingModule.self)?.toggle()
        }
    }

    /// Abrir la app cuando ya está en marcha, desde el Finder o Spotlight, enseña los ajustes.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        settingsWindow.show()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        modules.stopAll()
        pet.stop()
    }
}
