import AppKit
import IslandCore
@testable import ProjectIsland
import SwiftUI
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

/// No tiene nada que contar en el vistazo, como todos menos la batería.
private class QuietModule: IslandModule {
    class var descriptor: ModuleDescriptor { ModuleDescriptor(id: "quiet", name: "Callado") }
    required init(context: ModuleContext) {}
    func start() throws {}
    func stop() {}
    func compactView(for activity: Activity) -> CompactView { CompactView { Text("a") } trailing: { Text("b") } }
    var glance: AnyView? { nil }
    var panel: AnyView? { AnyView(Text("panel")) }
}

private final class TalkativeModule: QuietModule {
    override var glance: AnyView? { AnyView(Text("78 %")) }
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

    @Test("Sin notch, en reposo dibuja uno")
    func drawnNotch() throws {
        let island = IslandController(sight: { _ in .clear })
        island.followsPointer = false
        island.update(try farAwayWithoutNotch(), isDisplayAwake: true)
        #expect(island.model.phase == .idle)

        let raster = try Raster(IslandView(model: island.model, showsGuides: false), size: DesignTokens.panelSize)
        // El notch, más las dos curvas que lo unen con el borde de la pantalla.
        #expect(raster.inkedArea == CGRect(x: 158, y: 0, width: 164, height: 30))
        #expect(raster.alpha(480, 30) == 255 && raster.color(480, 30) == 0)
    }

    @Test("En un Mac sin batería, el cursor no abre un vistazo vacío. El clic sí abre el panel", arguments: [false, true])
    func emptyPeek(hasGlance: Bool) async throws {
        let island = try makeIsland()
        let modules = ModuleRegistry(
            modules: [hasGlance ? TalkativeModule.self : QuietModule.self], settings: SettingsStore(defaults: MemoryDefaults()),
            context: ModuleContext(post: { island.post($0) }, end: { island.end($0) }), endAll: { island.endAll(module: $0) }
        )
        island.modules = modules
        modules.startEnabled()
        island.pointerMoved(inside: true)
        if hasGlance {
            try await eventually { island.model.phase == .peek }
        } else {
            // Bastante más de lo que tarda en abrirse.
            try await Task.sleep(for: .milliseconds(600))
            #expect(island.model.phase == .idle)
        }
        island.send(.click)
        #expect(island.model.phase == .expanded)
        island.pointerMoved(inside: false)
        try await eventually { island.model.phase == .idle }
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
