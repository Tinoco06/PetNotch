import AppKit
import IslandCore
@testable import ProjectIsland
import SwiftUI
import Testing

/// Entrega clics directamente a una ventana. No pasan por macOS ni mueven el cursor, así que no
/// hacen falta permisos. Lo que no comprueban es si macOS se los daría a esa ventana: de eso se
/// encarga `scripts/diagnose.swift`.
func press(_ points: CGPoint..., in window: NSWindow, clickCount: Int = 1) throws {
    func send(_ type: NSEvent.EventType, _ point: CGPoint?) throws {
        let point = try #require(point)
        window.sendEvent(try #require(NSEvent.mouseEvent(
            // Los puntos llevan el origen arriba a la izquierda, como SwiftUI.
            with: type, location: NSPoint(x: point.x, y: window.frame.height - point.y), modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            eventNumber: 0, clickCount: clickCount, pressure: type == .leftMouseUp ? 0 : 1
        )))
    }
    try send(.leftMouseDown, points.first)
    for point in points.dropFirst() { try send(.leftMouseDragged, point) }
    try send(.leftMouseUp, points.last)
}

@Suite("Clics en la isla")
struct IslandClickTests {
    private let model = IslandModel()
    private let panel = OverlayPanel(level: .island)

    init() throws {
        let content = IslandHostingView(rootView: IslandView(model: model, showsGuides: false))
        content.sizingOptions = []
        content.safeAreaRegions = []
        panel.contentView = content
        panel.setFrame(try farAway().panelFrame(size: DesignTokens.panelSize), display: true)
        panel.orderFrontRegardless()
        model.notch = CGRect(x: 148, y: 0, width: 184, height: 33)
    }

    private func show(_ phase: IslandState.Phase, _ content: IslandModel.Content = .empty) {
        model.phase = phase
        model.content = content
        model.layout = IslandLayout(
            phase: phase, notch: model.notch, wings: .none, trailingGap: 264, metrics: DesignTokens.island
        )
        panel.contentView?.layoutSubtreeIfNeeded()
    }

    @Test("Un clic en cualquier punto del notch la abre, también en la primera fila", arguments: [0.25, 1, 16, 30])
    func opening(y: CGFloat) throws {
        var clicks = 0
        model.onClick = { clicks += 1 }
        show(.idle)
        for x in [152.0, 240, 328] { try press(CGPoint(x: x, y: y), in: panel) }
        #expect(clicks == 3)
    }

    @Test("Alrededor no recibe nada")
    func outside() throws {
        var clicks = 0
        model.onClick = { clicks += 1 }
        show(.idle)
        for (x, y) in [(240.0, 60.0), (100, 10), (400, 10)] { try press(CGPoint(x: x, y: y), in: panel) }
        #expect(clicks == 0)
    }

    /// Panel abierto con la tarjeta de volumen, y lo que pide al pulsarla.
    private func showVolume(isMuted: Bool = false) -> () -> (levels: [Double], mutes: [Bool]) {
        let volume = VolumeModel()
        volume.reading = VolumeReading(level: 0.5, isMuted: isMuted)
        volume.device = "Altavoces"
        var levels: [Double] = [], mutes: [Bool] = []
        volume.setLevel = { levels.append($0) }
        volume.setMuted = { mutes.append($0) }
        show(.expanded, .expanded([
            .init(id: "battery", view: AnyView(BatteryPanel(model: BatteryModel()))),
            .init(id: "volume", view: AnyView(VolumePanel(model: volume))),
        ]))
        return { (levels, mutes) }
    }

    @Test("La barra de volumen responde en 28 puntos de alto")
    func sliderHeight() throws {
        let requested = showVolume()
        for y in 118...144 { try press(CGPoint(x: 240, y: y), in: panel) }
        #expect(requested().levels.count == 27)
        #expect(requested().mutes.isEmpty)
        for y in [100.0, 152] { try press(CGPoint(x: 240, y: y), in: panel) }
        #expect(requested().levels.count == 27)
    }

    @Test("Arrastrarla sigue al cursor y llega a los dos extremos")
    func sliderDrag() throws {
        let requested = showVolume()
        try press(CGPoint(x: 150, y: 131), CGPoint(x: 220, y: 131), CGPoint(x: 460, y: 200), in: panel)
        let levels = requested().levels
        #expect(levels.count >= 3)
        #expect(levels == levels.sorted())
        #expect(levels.last == 1)
        try press(CGPoint(x: 150, y: 131), CGPoint(x: 20, y: 131), in: panel)
        #expect(requested().levels.last == 0)
    }

    @Test("El altavoz silencia y vuelve a activar", arguments: [false, true])
    func mute(isMuted: Bool) throws {
        let requested = showVolume(isMuted: isMuted)
        // El centro y dos esquinas de un botón de 28 × 28.
        for (x, y) in [(88.0, 122.0), (75, 109), (101, 135)] { try press(CGPoint(x: x, y: y), in: panel) }
        #expect(requested().mutes == [!isMuted, !isMuted, !isMuted])
        #expect(requested().levels.isEmpty)
    }
}
