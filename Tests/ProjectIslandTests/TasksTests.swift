import AppKit
import IslandCore
@testable import ProjectIsland
import SwiftUI
import Testing

@Suite("Avisos de tareas")
struct TaskNoticeTests {
    private func claude(_ event: String, type: String? = nil, cwd: String = "/Users/x/proyectos/isla") -> TaskNotice? {
        var fields: [String: Any] = [
            "hook_event_name": event, "cwd": cwd, "session_id": "1", "last_assistant_message": "secreto", "stop_hook_active": false,
        ]
        fields["notification_type"] = type
        return (try? JSONSerialization.data(withJSONObject: fields)).flatMap { TaskNotice(claudeEvent: $0, app: "a.b") }
    }

    @Test("Entiende los avisos de Claude Code que interesan y pasa por alto los demás")
    func claudeEvents() {
        #expect(claude("Stop")?.kind == .done)
        #expect(claude("StopFailure")?.kind == .failed)
        #expect(claude("Notification", type: "permission_prompt")?.kind == .waiting)
        #expect(claude("Notification", type: "idle_prompt") == nil)
        #expect(claude("Notification") == nil)
        #expect(claude("SubagentStop") == nil)
        #expect(TaskNotice(claudeEvent: Data("no".utf8), app: nil) == nil)
        #expect(TaskNotice(claudeEvent: Data(), app: nil) == nil)
    }

    @Test("Solo sale el nombre de la carpeta, y nada de la conversación")
    func privacy() throws {
        let notice = try #require(claude("Stop"))
        #expect(notice.userInfo == ["kind": "done", "name": "isla", "app": "a.b"])
        #expect(claude("Stop", cwd: "/Users/x/isla/.claude/worktrees/rama-1")?.name == "isla")
    }

    @Test("Un nombre raro no rompe nada: se limpia, se recorta o se descarta")
    func names() {
        #expect(TaskNotice(kind: .done, name: " a\nb\t", app: nil)?.name == "a b")
        #expect(TaskNotice(kind: .done, name: String(repeating: "x", count: 500), app: nil)?.name.count == TaskNotice.longestName)
        #expect(TaskNotice(kind: .done, name: " \n ", app: nil) == nil)
        #expect(TaskNotice(userInfo: ["kind": "otro", "name": "x"]) == nil)
        #expect(TaskNotice(userInfo: ["kind": 3, "name": "x"]) == nil)
        #expect(TaskNotice(userInfo: nil) == nil)
    }

    @Test("La orden manda el aviso y termina bien, y sin ella la app se abre")
    func command() {
        var sent: [TaskNotice] = []
        func run(_ arguments: String...) -> Int32? {
            NotifyCommand.run(["app"] + arguments, environment: ["__CFBundleIdentifier": "a.b"], input: { Data() }) { sent.append($0) }
        }
        #expect(run() == nil && run("-Demo", "tareas") == nil)
        #expect(run("notify", "done", "Mi", "app") == 0)
        #expect(sent == [TaskNotice(kind: .done, name: "Mi app", app: "a.b")])
        // Lo que no se entiende de Claude Code no debe pararlo.
        #expect(run("notify", "claude") == 0)
        #expect(run("notify") == 64 && run("notify", "done") == 64 && run("notify", "nada", "x") == 64)
        #expect(sent.count == 1)
    }

    @Test("Guarda el último aviso de cada tarea, y pocos")
    func inbox() throws {
        var inbox = TaskInbox()
        let now = ContinuousClock.now
        for name in ["a", "b", "a"] { inbox.add(try #require(TaskNotice(kind: .done, name: name, app: nil)), at: now) }
        #expect(inbox.entries.map(\.notice.name) == ["a", "b"])
        for i in 0..<20 { inbox.add(try #require(TaskNotice(kind: .done, name: "\(i)", app: nil)), at: now) }
        #expect(inbox.entries.count == TaskInbox.limit && inbox.entries.first?.notice.name == "19")
    }
}

@Suite("Avisos de tareas en la isla")
struct TasksIslandTests {
    private final class Cues { var all: [PetCue] = [] }
    private let island = IslandController(sight: { _ in .clear }), cues = Cues()
    private let modules: ModuleRegistry

    init() throws {
        let island = island, cues = cues
        modules = ModuleRegistry(
            modules: [TasksModule.self, TimerModule.self], settings: SettingsStore(defaults: MemoryDefaults()),
            context: ModuleContext(post: { island.post($0) }, end: { island.end($0) }, tellPet: { cues.all.append($0) }),
            endAll: { island.endAll(module: $0) }
        )
        island.modules = modules
        island.followsPointer = false
        island.update(try farAway(), isDisplayAwake: true)
        modules.startEnabled()
    }

    private func notice(_ kind: TaskNotice.Kind, _ name: String = "isla") throws -> TaskNotice {
        try #require(TaskNotice(kind: kind, name: name, app: "a.b"))
    }

    @Test("Baja una línea por debajo del notch, con la forma del vistazo")
    func line() throws {
        defer { modules.stopAll() }
        let tasks = try #require(modules.module(TasksModule.self))
        #expect(modules.pages == [.focus])
        tasks.show(try notice(.done))
        #expect(island.model.phase == .compact)
        #expect(island.model.layout.frame == CGRect(x: 118, y: 0, width: 244, height: 61))
        #expect(modules.pages == [.now, .focus] && modules.panels(on: .now).map(\.id) == ["tasks"])
        #expect(cues.all == [.celebrate])
        tasks.show(try notice(.failed))
        #expect(cues.all == [.celebrate, .startle])
    }

    @Test("El contorno lleva el color del aviso, y sin aviso no hay contorno")
    func tint() throws {
        defer { modules.stopAll() }
        let tasks = try #require(modules.module(TasksModule.self))
        #expect(island.model.tint == nil)
        for kind in [TaskNotice.Kind.done, .failed, .waiting] {
            tasks.show(try notice(kind))
            #expect(island.model.tint == kind.color)
        }
        island.send(.click)
        #expect(island.model.tint == nil)
    }

    @Test("Que una tarea termine no tapa a otra que espera")
    func priorities() throws {
        defer { modules.stopAll() }
        let tasks = try #require(modules.module(TasksModule.self))
        tasks.show(try notice(.waiting, "a"))
        tasks.show(try notice(.done, "b"))
        guard case .compact("tasks.waiting", _) = island.model.content else { Issue.record("Debería seguir esperando"); return }
    }

    @Test("Un aviso de fuera que no se entiende no enseña nada")
    func nonsense() async throws {
        defer { modules.stopAll() }
        let tasks = try #require(modules.module(TasksModule.self))
        // Uno válido lo enseñaría también la app abierta en este Mac.
        DistributedNotificationCenter.default().postNotificationName(
            TaskNotice.notification, object: nil, userInfo: ["kind": "nada", "name": "prueba"], deliverImmediately: true
        )
        try await Task.sleep(for: .milliseconds(200))
        #expect(tasks.model.inbox.entries.isEmpty && island.model.phase == .idle)
    }

    @Test("Los botones de la tarjeta llevan a la app y borran los avisos")
    func buttons() throws {
        let model = TasksModel(), panel = OverlayPanel(level: .island)
        var opened: [String] = []
        model.open = { opened.append($0) }
        model.inbox.add(try notice(.waiting), at: .now)
        panel.contentView = NSHostingView(rootView: TasksPanel(model: model).frame(width: 332, height: 52))
        panel.setFrame(CGRect(x: -30_000, y: 0, width: 332, height: 52), display: true)
        panel.orderFrontRegardless()
        panel.contentView?.layoutSubtreeIfNeeded()
        for x in stride(from: 200.0, to: 330, by: 4) where !model.inbox.entries.isEmpty {
            try press(CGPoint(x: x, y: 26), in: panel)
        }
        #expect(!opened.isEmpty && Set(opened) == ["a.b"])
        #expect(model.inbox.entries.isEmpty)
    }
}
