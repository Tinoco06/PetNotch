import AppKit
import IslandCore
@testable import ProjectIsland
import Testing

@Suite("Ventanas")
struct OverlayPanelTests {
    @Test("No quita el foco ni tapa alertas, y se oculta a pantalla completa", arguments: [NSWindow.Level.island, .pet])
    func configuration(level: NSWindow.Level) {
        let panel = OverlayPanel(level: level)
        #expect(!panel.canBecomeKey)
        #expect(!panel.canBecomeMain)
        #expect(panel.styleMask.contains(.nonactivatingPanel))
        #expect(!panel.isOpaque)
        #expect(!panel.hasShadow)
        #expect(panel.animationBehavior == .none)
        #expect(panel.level == level)
        #expect(level.rawValue <= NSWindow.Level.statusBar.rawValue + 1)
        #expect(panel.collectionBehavior.contains([.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]))
    }

    @Test("AppKit no la mueve del borde superior")
    func keepsRequestedFrame() {
        let frame = CGRect(x: 615, y: 847, width: 480, height: 260)
        #expect(OverlayPanel(level: .island).constrainFrameRect(frame, to: NSScreen.main) == frame)
    }
}

@Suite("Controlador de la isla")
struct IslandControllerTests {
    private func makeIsland() throws -> IslandController {
        let island = IslandController(sight: { _ in .clear })
        island.followsPointer = false
        island.update(try farAway(), isDisplayAwake: true)
        return island
    }

    @Test("Sigue al notch, a la pantalla dormida y a la falta de notch")
    func availability() throws {
        let island = try makeIsland()
        #expect(island.model.phase == .idle)
        #expect(island.model.notch == CGRect(x: 148, y: 0, width: 184, height: 33))
        island.update(try farAway(), isDisplayAwake: false)
        #expect(island.model.phase == .hidden)
        island.update(nil, isDisplayAwake: true)
        #expect(island.model.phase == .hidden)
        island.update(try farAway(), isDisplayAwake: true)
        #expect(island.model.phase == .idle)
    }

    private final class World { var sight = WindowSight.clear }

    private func sightChanged(_ sight: WindowSight, in world: World) {
        world.sight = sight
        // Cualquiera de los dos avisos hace que se vuelva a mirar.
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
    }

    @Test("Con la sesión bloqueada se oculta a los dos segundos, y al desbloquear vuelve")
    func locked() async throws {
        let world = World()
        let island = IslandController(sight: { [world] _ in world.sight })
        island.followsPointer = false
        island.update(try farAway(), isDisplayAwake: true)
        sightChanged(.leaving, in: world)
        #expect(island.model.phase == .idle)
        try await eventually { island.model.phase == .hidden }

        // Nada la saca mientras dure: ni un aviso, ni que se encienda la pantalla.
        island.post(Activity(id: "x", module: "x", priority: .ongoing, duration: nil))
        island.update(try farAway(), isDisplayAwake: true)
        #expect(island.model.phase == .hidden)
        sightChanged(.clear, in: world)
        #expect(island.model.phase == .compact)
    }

    @Test("Un cambio de escritorio cancelado no la oculta, y a pantalla completa se oculta al momento")
    func spaces() async throws {
        let world = World()
        let island = IslandController(sight: { [world] _ in world.sight })
        island.followsPointer = false
        island.update(try farAway(), isDisplayAwake: true)
        sightChanged(.leaving, in: world)
        sightChanged(.clear, in: world)
        try await Task.sleep(for: WindowSight.leavingGrace + .milliseconds(200))
        #expect(island.model.phase == .idle)
        sightChanged(.gone, in: world)
        #expect(island.model.phase == .hidden)
        sightChanged(.arriving, in: world)
        #expect(island.model.phase == .hidden)
        sightChanged(.clear, in: world)
        #expect(island.model.phase == .idle)
    }

    @Test("Apagarla y encenderla la devuelve aunque macOS aún no diga que se ve")
    func reenabled() throws {
        let world = World()
        let island = IslandController(sight: { [world] _ in world.sight })
        island.followsPointer = false
        island.update(try farAway(), isDisplayAwake: true)
        island.isEnabled = false
        sightChanged(.gone, in: world)
        #expect(island.model.phase == .hidden)
        world.sight = .leaving
        island.isEnabled = true
        #expect(island.model.phase == .idle)
    }

    @Test("Un aviso aparece y se retira solo")
    func transient() async throws {
        let island = try makeIsland()
        island.post(Activity(id: "x", module: "x", priority: .transient, duration: .milliseconds(60)))
        #expect(island.model.phase == .compact)
        try await eventually { island.model.phase == .idle }
    }

    @Test("Un aviso que caduca mientras se dibuja también se retira", arguments: [50, 200, 1000])
    func expiresWhileDrawing(microseconds: Int) async throws {
        let island = try makeIsland()
        island.followsPointer = true
        island.post(Activity(id: "x", module: "x", priority: .transient, duration: .microseconds(microseconds)))
        try await eventually(within: .seconds(2)) { island.model.phase == .idle }
    }

    @Test("Avisa al abrirse y al cerrarse, una vez cada una")
    func openChanges() async throws {
        let island = try makeIsland()
        var changes: [Bool] = []
        island.onOpenChange = { changes.append($0) }
        island.send(.pointer(inside: true))
        try await eventually { island.model.phase == .peek }
        island.send(.click)
        #expect(island.model.phase == .expanded)
        island.send(.pointer(inside: false))
        try await eventually { island.model.phase == .idle }
        #expect(changes == [true, false])
    }

    @Test("50 aperturas y cierres seguidos terminan en reposo")
    func rapidToggling() throws {
        let island = try makeIsland()
        for _ in 0..<50 {
            island.send(.click)
            #expect(island.model.layout.frame.size == DesignTokens.island.expandedSize)
            island.send(.dismiss)
        }
        #expect(island.model.phase == .idle)
        #expect(island.model.layout.frame == CGRect(x: 150, y: 0, width: 180, height: 31))
    }
}
