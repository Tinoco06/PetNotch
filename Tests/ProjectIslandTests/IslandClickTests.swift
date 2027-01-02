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

    private func show(_ phase: IslandState.Phase, _ content: IslandModel.Content = .empty, metrics: IslandMetrics = DesignTokens.island) {
        model.phase = phase
        model.content = content
        model.layout = IslandLayout(
            phase: phase, notch: model.notch, wings: .none, trailingGap: 264, metrics: metrics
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

    @Test("Un notch dibujado se pulsa igual, de arriba abajo, y alrededor tampoco recibe nada", arguments: [0.25, 1, 16, 29])
    func drawnNotch(y: CGFloat) throws {
        let geometry = try farAwayWithoutNotch()
        var clicks = 0
        model.onClick = { clicks += 1 }
        model.notch = geometry.notchFrame(in: geometry.panelFrame(size: DesignTokens.panelSize))
        show(.idle, metrics: DesignTokens.island(at: geometry))
        for x in [168.0, 240, 312] { try press(CGPoint(x: x, y: y), in: panel) }
        #expect(clicks == 3)
        for (x, y) in [(240.0, 40.0), (140, 10), (340, 10)] { try press(CGPoint(x: x, y: y), in: panel) }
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
}
