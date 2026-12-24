import AppKit
import Carbon.HIToolbox
import os

/// Atajos que funcionan con cualquier app delante.
///
/// No lee el teclado ni pide permisos: macOS avisa de esas combinaciones y de ninguna otra.
///
/// `@MainActor` ya es lo normal en este módulo, pero en release el compilador lo olvida al ver un
/// `isolated deinit` y no compila.
@MainActor
final class Hotkeys {
    /// La de los recordatorios no está en Windows: aquí se escriben en el notch. Allí hay una para ocultar
    /// la isla, que aquí sobra: en reposo no se ve, y apagarla pararía los temporizadores.
    enum Action: String, CaseIterable {
        case panel, reminder, focusMode, recording
    }

    private static let signature: OSType = 0x5045_544E // "PETN"

    private let log = Logger(category: "hotkeys")
    private let onPress: (Action) -> Void
    private var registered: [Action: EventHotKeyRef] = [:]
    private var handler: EventHandlerRef?

    init(onPress: @escaping (Action) -> Void) { self.onPress = onPress }

    /// - Returns: `false` si ya la usa otro de estos atajos o macOS no la admite.
    @discardableResult
    func set(_ shortcut: Shortcut?, for action: Action) -> Bool {
        if let old = registered.removeValue(forKey: action) { UnregisterEventHotKey(old) }
        guard let shortcut else { return true }
        listen()
        var reference: EventHotKeyRef?
        let id = EventHotKeyID(signature: Self.signature, id: UInt32(Action.allCases.firstIndex(of: action) ?? 0))
        let status = RegisterEventHotKey(UInt32(shortcut.key), shortcut.carbonModifiers, id, GetEventDispatcherTarget(), 0, &reference)
        guard status == noErr, let reference else {
            log.error("atajo \(action.rawValue, privacy: .public) sin registrar: \(status)")
            return false
        }
        registered[action] = reference
        return true
    }

    /// Una sola vez, y solo si hay algún atajo. Vive lo que la app.
    private func listen() {
        guard handler == nil else { return }
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(), { _, event, context in
            var id = EventHotKeyID()
            let status = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                MemoryLayout<EventHotKeyID>.size, nil, &id
            )
            guard status == noErr, let context, id.signature == Hotkeys.signature else { return OSStatus(eventNotHandledErr) }
            let index = Int(id.id)
            // Los avisos de Carbon llegan al hilo principal, y la app no suelta nunca este objeto.
            MainActor.assumeIsolated {
                let hotkeys = Unmanaged<Hotkeys>.fromOpaque(context).takeUnretainedValue()
                if Action.allCases.indices.contains(index) { hotkeys.onPress(Action.allCases[index]) }
            }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    isolated deinit {
        registered.values.forEach { UnregisterEventHotKey($0) }
        if let handler { RemoveEventHandler(handler) }
    }
}
