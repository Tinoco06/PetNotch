import AppKit
import IslandCore
@testable import ProjectIsland
import SwiftUI
import Testing

private let start = ContinuousClock.now

@Suite("Pomodoro")
struct PomodoroLogicTests {
    @Test("Cuatro rondas, con descansos cortos y uno largo al final, y vuelta a empezar")
    func rounds() {
        var pomodoro = Pomodoro(), seen: [String] = []
        for _ in 0..<9 {
            seen.append("\(pomodoro.phase) \(pomodoro.round)")
            pomodoro.start(at: start)
            pomodoro.finish()
            #expect(!pomodoro.isActive)
        }
        #expect(seen == [
            "focus 1", "shortBreak 1", "focus 2", "shortBreak 2", "focus 3", "shortBreak 3", "focus 4", "longBreak 4", "focus 1",
        ])
    }

    @Test("Las mismas duraciones que en Windows")
    func lengths() throws {
        #expect(Pomodoro.Phase.allCases.map(\.minutes) == [25, 5, 15] && Pomodoro.rounds == 4)
        let file = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../../windows/src/PetNotch.Core/Settings/PetNotchSettings.cs").standardizedFileURL
        let windows = try String(contentsOf: file, encoding: .utf8)
        for setting in ["FocusMinutes { get; init; } = 25", "ShortBreakMinutes { get; init; } = 5", "LongBreakMinutes { get; init; } = 15", "RoundsBeforeLongBreak { get; init; } = 4"] {
            #expect(windows.contains(setting), "\(setting)")
        }
    }

    @Test("Saltar sigue si estaba corriendo, y si no, espera")
    func skip() {
        var pomodoro = Pomodoro()
        pomodoro.start(at: start)
        pomodoro.skip(at: start + .seconds(60))
        #expect(pomodoro.phase == .shortBreak && pomodoro.isRunning)
        #expect(pomodoro.countdown.end == start + .seconds(360))
        pomodoro.pause(at: start + .seconds(60))
        pomodoro.skip(at: start + .seconds(60))
        #expect(pomodoro.phase == .focus && pomodoro.round == 2 && !pomodoro.isActive && pomodoro.isWaiting)
        pomodoro.cancel()
        #expect(pomodoro == Pomodoro() && !pomodoro.isWaiting)
    }
}

@Suite("Módulo del pomodoro")
final class PomodoroModuleTests {
    private var log: [String] = []
    private lazy var module: PomodoroModule = {
        let module = PomodoroModule(context: ModuleContext(
            post: { [unowned self] in log.append("post \($0.id)") }, end: { [unowned self] in log.append("end \($0)") },
            tellPet: { [unowned self] in log.append("\($0)") }, holdFocusMode: { [unowned self] in log.append("focus \($0)") }
        ))
        module.chime = { [unowned self] in log.append("chime") }
        module.start()
        return module
    }()

    @Test("Trabajando pide silencio; en pausa y descansando, no")
    func focusMode() {
        module.model.change { $0.start(at: $1) }
        #expect(log == ["focus true", "end pomodoro.done", "post pomodoro.running", #"quietTime(true, by: "pomodoro")"#])
        log = []
        module.model.change { $0.pause(at: $1) }
        module.model.change { $0.resume(at: $1) }
        module.model.change { $0.skip(at: $1) }
        #expect(log == ["focus false", "focus true", "focus false"])
        log = []
        module.stop()
        #expect(log == ["focus false", "end pomodoro.running", #"quietTime(false, by: "pomodoro")"#])
    }

    @Test("Al acabar una fase avisa y prepara la siguiente, sin empezarla")
    func finishes() async throws {
        // Quedan 60 ms de la primera.
        module.model.change { $0.start(at: $1 - .seconds(25 * 60) + .milliseconds(60)) }
        log = []
        try await eventually { !self.log.isEmpty }
        #expect(log == [
            "post pomodoro.done", "end pomodoro.running", "focus false", "chime", #"quietTime(false, by: "pomodoro")"#, "celebrate",
        ])
        #expect(module.model.pomodoro.phase == .shortBreak && !module.model.pomodoro.isActive)
        #expect(module.model.finished == .focus)
    }
}

/// La isla con sus módulos de verdad, en una pantalla inventada.
@Suite("Páginas del panel y modo concentración")
struct PanelPageTests {
    private let island = IslandController(sight: { _ in .clear })
    private let modules: ModuleRegistry

    init() throws {
        let island = island
        modules = ModuleRegistry(
            settings: SettingsStore(defaults: MemoryDefaults()),
            context: ModuleContext(
                post: { island.post($0) }, end: { island.end($0) }, holdFocusMode: { island.holdFocusMode($0) }
            ),
            endAll: { island.endAll(module: $0) }
        )
        island.modules = modules
        island.followsPointer = false
        island.update(try farAway(), isDisplayAwake: true)
        modules.startEnabled()
        modules.module(TasksModule.self)?.show(try #require(TaskNotice(kind: .done, name: "x", app: nil)))
        island.endAll(module: "tasks")
    }

    private var cards: [String] {
        if case .expanded(let items) = island.model.content { items.map(\.id) } else { [] }
    }

    @Test("Cada página enseña lo suyo, y se vuelve a abrir por la última")
    func pages() {
        defer { modules.stopAll() }
        island.send(.click)
        #expect(island.model.pages == [.now, .focus, .calendar] && island.model.page == .now)
        #expect(cards.first == "tasks" && !cards.contains("timer"))
        island.model.onPage(.focus)
        #expect(cards == ["timer", "pomodoro", "reminders"] && island.model.page == .focus)
        island.send(.dismiss)
        island.send(.click)
        #expect(island.model.page == .focus)
    }

    @Test("Un clic en lo que está pasando abre su página")
    func opensWhereItMatters() throws {
        defer { modules.stopAll() }
        let timer = try #require(modules.module(TimerModule.self))
        timer.model.change { $0.countdown.start(for: .seconds(600), at: $1) }
        island.send(.click)
        #expect(island.model.page == .focus)
        // Con el panel abierto, un aviso no cambia de página al usuario.
        island.model.onPage(.now)
        island.post(Activity(id: "timer.x", module: "timer", priority: .critical, duration: nil))
        #expect(island.model.page == .now)
    }

    @Test("Una página que se queda sin tarjetas desaparece")
    func emptyPage() {
        defer { modules.stopAll() }
        island.send(.click)
        island.model.onPage(.focus)
        island.send(.dismiss)
        modules.setEnabled(false, id: "timer")
        modules.setEnabled(false, id: "pomodoro")
        modules.setEnabled(false, id: "reminders")
        island.send(.click)
        #expect(island.model.pages == [.now, .calendar] && island.model.page == .now && !cards.isEmpty)
    }

    @Test("Trabajar con el pomodoro calla lo pasajero, y al parar vuelve")
    func pomodoroSilences() throws {
        defer { modules.stopAll() }
        let pomodoro = try #require(modules.module(PomodoroModule.self))
        pomodoro.model.change { $0.start(at: $1) }
        #expect(island.model.isFocusMode)
        island.post(BatteryAlerts.Alert.unplugged.activity)
        guard case .compact("pomodoro.running", _) = island.model.content else { Issue.record("Debería seguir el pomodoro"); return }
        // En concentración no hay luz: el aviso no se vería.
        var arrived = false
        island.shine(.green) { arrived = true }
        #expect(arrived)
        modules.setEnabled(false, id: "pomodoro")
        #expect(!island.model.isFocusMode)
    }

    @Test("El botón de Ajustes cierra el panel y los abre")
    func settings() {
        defer { modules.stopAll() }
        var opened = 0
        island.openSettings = { opened += 1 }
        island.send(.click)
        island.model.onSettings()
        #expect(opened == 1 && !island.model.phase.isOpen)
    }
}

@Suite("Clics en la cabecera del panel")
struct PanelHeaderClickTests {
    @Test("Los botones responden a los lados del notch, también en la primera fila", arguments: [1.0, 16, 30])
    func buttons(y: Double) throws {
        let model = IslandModel(), panel = OverlayPanel(level: .island)
        let content = IslandHostingView(rootView: IslandView(model: model, showsGuides: false))
        content.sizingOptions = []
        content.safeAreaRegions = []
        panel.contentView = content
        panel.setFrame(try farAway().panelFrame(size: DesignTokens.panelSize), display: true)
        panel.orderFrontRegardless()
        var events: [String] = []
        model.onPage = { events.append("\($0)") }
        model.onFocusMode = { events.append("concentración") }
        model.onSettings = { events.append("ajustes") }
        model.notch = CGRect(x: 148, y: 0, width: 184, height: 33)
        model.pages = [.now, .focus]
        model.phase = .expanded
        model.content = .expanded([.init(id: "x", view: AnyView(Text(verbatim: "x")))])
        model.layout = IslandLayout(phase: .expanded, notch: model.notch, wings: .none, trailingGap: 264, metrics: DesignTokens.island)
        content.layoutSubtreeIfNeeded()

        for x in stride(from: 52.0, to: 430, by: 6) {
            let count = events.count
            try press(CGPoint(x: x, y: y), in: panel)
            // Nada debajo del notch, donde no se vería.
            if events.count > count { #expect(!(148...332).contains(x), "\(x)") }
        }
        #expect(NSOrderedSet(array: events).array as? [String] == ["now", "focus", "concentración", "ajustes"])
    }
}
