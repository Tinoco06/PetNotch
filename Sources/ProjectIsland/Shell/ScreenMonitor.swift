import AppKit
import IslandCore
import os

/// Lo que la app necesita saber de las pantallas.
struct ScreenState {
    /// El notch, de verdad o dibujado. `nil` si no hay pantallas.
    var geometry: NotchGeometry?
    /// `false` con la pantalla apagada: no hay nada que dibujar.
    var isAwake: Bool
}

/// Único punto de la app que lee `NSScreen`. Avisa de dónde está el notch al arrancar y
/// cada vez que cambian las pantallas, se apagan o el Mac despierta.
final class ScreenMonitor: NSObject {
    private let log = Logger(category: "screen")
    private let onUpdate: (ScreenState) -> Void
    private var isAwake = true
    /// El último alto que se ha visto. Cuando la barra de menús se esconde sola, macOS no lo dice.
    private var menuBarHeight: CGFloat = 25

    init(onUpdate: @escaping (ScreenState) -> Void) {
        self.onUpdate = onUpdate
    }

    func start() {
        let workspace = NSWorkspace.shared.notificationCenter
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        // Al despertar se vuelve a colocar aunque nada haya cambiado: hay apps de notch
        // que desaparecen tras un reposo largo.
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            workspace.addObserver(self, selector: #selector(screensWoke), name: name, object: nil)
        }
        workspace.addObserver(
            self, selector: #selector(screensSlept), name: NSWorkspace.screensDidSleepNotification, object: nil
        )
        isAwake = CGDisplayIsAsleep(CGMainDisplayID()) == 0
        update(reason: "arranque")
    }

    @objc private func screensChanged(_ notification: Notification) {
        update(reason: notification.name.rawValue)
    }

    @objc private func screensWoke(_ notification: Notification) {
        // El Mac puede despertar un momento con la pantalla apagada.
        isAwake = CGDisplayIsAsleep(CGMainDisplayID()) == 0
        update(reason: notification.name.rawValue)
    }

    @objc private func screensSlept(_ notification: Notification) {
        isAwake = false
        update(reason: notification.name.rawValue)
    }

    private func update(reason: String) {
        let screens = NSScreen.screens
        if let main = screens.first, main.frame.maxY > main.visibleFrame.maxY {
            menuBarHeight = main.frame.maxY - main.visibleFrame.maxY
        }
        let geometry = NotchGeometry.choose(from: screens.map { ScreenMetrics($0) }, menuBarHeight: menuBarHeight)

        let found = geometry.map { "notch\($0.isDrawn ? " dibujado" : "") \($0.notch) en pantalla \($0.screen)" } ?? "sin pantallas"
        log.notice("\(reason, privacy: .public): \(screens.count) pantallas, \(found, privacy: .public), encendida \(self.isAwake)")
        onUpdate(ScreenState(geometry: geometry, isAwake: isAwake))
    }
}

private extension ScreenMetrics {
    init(_ screen: NSScreen) {
        self.init(
            frame: screen.frame,
            topInset: screen.safeAreaInsets.top,
            leftAuxWidth: screen.auxiliaryTopLeftArea?.width,
            rightAuxWidth: screen.auxiliaryTopRightArea?.width,
            scale: screen.backingScaleFactor
        )
    }
}
