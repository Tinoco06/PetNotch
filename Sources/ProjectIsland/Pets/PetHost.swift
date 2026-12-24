import Foundation
import Observation
import IslandCore
import os
import PetCore

/// Enciende, apaga y esconde a la mascota. Apagada no queda nada suyo en memoria.
@Observable
final class PetHost {
    private let log = Logger(category: "pet")
    private let settings: SettingsStore
    private let load: (URL) throws -> PetSprites
    private let makeEngine: (PetSprites, PetStage, PetActivity, Bool) -> PetEngine
    @ObservationIgnored private lazy var alarm = Alarm { [weak self] in self?.show() }

    private var screen = ScreenState(geometry: nil, isAwake: true)
    private var isIslandOpen = false
    /// Módulos con las alas fuera un buen rato. Puede haber más de uno.
    private var quietModules: Set<String> = []
    private var isQuietTime: Bool { !quietModules.isEmpty }
    private(set) var engine: PetEngine?
    /// Escondida por un rato, no apagada.
    private(set) var isAway = false
    /// Por qué no puede aparecer.
    private(set) var failure: String?

    /// Entre cuáles se puede elegir.
    let breeds: [PetBreed]
    var name: String { breed?.name ?? String(localized: "the pet") }

    init(
        settings: SettingsStore,
        breeds: [PetBreed] = PetAssetManager.breeds(in: PetAssetManager.bundled),
        load: @escaping (URL) throws -> PetSprites = { try PetAssetManager.load($0) },
        makeEngine: @escaping (PetSprites, PetStage, PetActivity, Bool) -> PetEngine = {
            PetEngine(sprites: $0, stage: $1, activity: $2, isDisplayAwake: $3)
        }
    ) {
        self.settings = settings
        self.breeds = breeds
        // La elegida puede no venir en esta versión.
        breed = breeds.first { $0.id == settings.petID } ?? breeds.first
        isEnabled = settings.isPetEnabled
        activity = settings.petActivity
        isAnimated = settings.isPetAnimated
        self.load = load
        self.makeEngine = makeEngine
    }

    // MARK: Sistema

    func update(_ screen: ScreenState) {
        let moved = screen.geometry != self.screen.geometry
        self.screen = screen
        // En otra pantalla o resolución cambia todo: empieza de nuevo.
        if moved { stop() }
        engine?.isDisplayAwake = screen.isAwake
        startIfNeeded()
    }

    func setIslandOpen(_ open: Bool) {
        isIslandOpen = open
        engine?.setIslandOpen(open)
    }

    /// Lo que cuentan los módulos.
    func hear(_ cue: PetCue) {
        guard case .quietTime(let quiet, let module) = cue else { engine?.hear(cue); return }
        let wasQuiet = isQuietTime
        if quiet { quietModules.insert(module) } else { quietModules.remove(module) }
        if isQuietTime != wasQuiet { engine?.setQuietTime(quiet) }
    }

    // MARK: Usuario

    var isEnabled: Bool {
        didSet {
            settings.isPetEnabled = isEnabled
            isEnabled ? show() : stop()
        }
    }

    /// La elegida. Al cambiar, la nueva sale de detrás del notch.
    var breed: PetBreed? {
        didSet {
            guard breed != oldValue else { return }
            settings.petID = breed?.id
            stop()
            if isEnabled { show() }
        }
    }

    /// Si se ve también sobre apps a pantalla completa.
    @ObservationIgnored var showsInFullScreen = false {
        didSet { engine?.showsInFullScreen = showsInFullScreen }
    }

    var activity: PetActivity {
        didSet {
            settings.petActivity = activity
            engine?.setActivity(activity)
        }
    }

    /// Con `false` se queda en poses fijas.
    var isAnimated: Bool {
        didSet {
            settings.isPetAnimated = isAnimated
            engine?.isAnimated = isAnimated
        }
    }

    /// Vuelve sola, y también al abrir la app otra vez.
    func hide(for duration: Duration = .seconds(3600)) {
        isAway = true
        stop()
        alarm.set(.now + duration, tolerance: .seconds(5))
    }

    func show() {
        isAway = false
        alarm.set(nil)
        startIfNeeded()
    }

    func stop() {
        guard let engine else { return }
        engine.stop()
        self.engine = nil
        log.notice("mascota retirada")
    }

    // MARK: Ciclo de vida

    private func startIfNeeded() {
        guard engine == nil, isEnabled, !isAway, let geometry = screen.geometry else { return }
        do {
            guard let breed else { throw PetManifestError(String(localized: "The app comes without any pets.")) }
            let sprites = try load(breed.folder)
            let engine = makeEngine(sprites, PetStage(geometry: geometry, manifest: sprites.manifest), activity, screen.isAwake)
            engine.view.makeMenu = { [weak self] in self.map(PetMenu.contextual) }
            engine.isAnimated = isAnimated
            engine.showsInFullScreen = showsInFullScreen
            self.engine = engine
            failure = nil
            if isQuietTime { engine.setQuietTime(true) }
            engine.start()
            if isIslandOpen { engine.setIslandOpen(true) }
        } catch {
            // Sin su arte no aparece, y el resto de la app sigue igual.
            failure = "\(error)"
            log.error("la mascota no puede aparecer: \("\(error)", privacy: .public)")
        }
    }
}
