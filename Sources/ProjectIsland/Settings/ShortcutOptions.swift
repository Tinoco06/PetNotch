import AppKit
import Observation
import SwiftUI

/// Los atajos que ha elegido el usuario. Al principio no hay ninguno: cualquiera podría ser ya de otra
/// app.
@Observable
final class ShortcutOptions {
    private let settings: SettingsStore
    private let hotkeys: Hotkeys
    private(set) var chosen: [Hotkeys.Action: Shortcut] = [:]
    /// Por qué no vale el último que se intentó.
    private(set) var problems: [Hotkeys.Action: String] = [:]
    /// El que se está grabando.
    private(set) var recording: Hotkeys.Action?
    @ObservationIgnored private var monitor: Any?

    init(settings: SettingsStore, hotkeys: Hotkeys) {
        self.settings = settings
        self.hotkeys = hotkeys
        for action in Hotkeys.Action.allCases {
            guard let shortcut = settings.shortcut(for: action), hotkeys.set(shortcut, for: action) else { continue }
            chosen[action] = shortcut
        }
    }

    func set(_ shortcut: Shortcut?, for action: Hotkeys.Action) {
        problems[action] = nil
        if let shortcut {
            if chosen.contains(where: { $0.key != action && $0.value == shortcut }) {
                problems[action] = String(localized: "You already use \(shortcut.symbols) for something else here.")
            } else if shortcut.isTakenByMacOS {
                problems[action] = String(localized: "macOS already uses \(shortcut.symbols).")
            } else if !hotkeys.set(shortcut, for: action) {
                problems[action] = String(localized: "macOS doesn’t allow \(shortcut.symbols).")
            }
            guard problems[action] == nil else {
                // El que hubiera sigue valiendo.
                hotkeys.set(chosen[action], for: action)
                return
            }
        } else {
            hotkeys.set(nil, for: action)
        }
        chosen[action] = shortcut
        settings.setShortcut(shortcut, for: action)
    }

    /// Lo que se ha tecleado en Ajustes. Si no vale, dice por qué y deja el que hubiera.
    func set(_ typed: Shortcut?, orExplain action: Hotkeys.Action) {
        guard let typed else {
            problems[action] = String(localized: "Use at least two of ⌃ ⌥ ⇧ ⌘, so that it doesn’t get in the way.")
            return
        }
        set(typed, for: action)
    }

    // MARK: Grabar

    /// Espera a que se teclee una combinación en Ajustes. Mientras tanto los demás no actúan: así se
    /// puede pulsar cualquiera.
    func record(_ action: Hotkeys.Action) {
        stopRecording()
        recording = action
        for other in Hotkeys.Action.allCases { hotkeys.set(nil, for: other) }
        // Solo ve lo que se teclea en las ventanas de esta app.
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            typed(event)
            return nil
        }
    }

    func typed(_ event: NSEvent) {
        guard let action = recording else { return }
        stopRecording()
        // Escape lo deja como estaba.
        guard event.charactersIgnoringModifiers != "\u{1B}" else { return }
        set(Shortcut(key: event.keyCode, modifiers: event.modifierFlags), orExplain: action)
    }

    /// También al cerrar Ajustes: si no, los atajos seguirían sin actuar y se perdería lo que se teclee.
    func stopRecording() {
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
        guard recording != nil else { return }
        recording = nil
        for action in Hotkeys.Action.allCases { hotkeys.set(chosen[action], for: action) }
    }
}

extension Hotkeys.Action {
    var name: String {
        switch self {
        case .panel: String(localized: "Open the panel")
        case .reminder: String(localized: "Write a reminder")
        case .focusMode: String(localized: "Focus mode")
        case .recording: String(localized: "Start or stop recording")
        }
    }
}

/// Una fila por acción: se pulsa y se teclea la combinación.
struct ShortcutsView: View {
    let options: ShortcutOptions

    var body: some View {
        Form {
            Section {
                ForEach(Hotkeys.Action.allCases, id: \.self) { action in
                    LabeledContent {
                        HStack(spacing: 6) {
                            Button { options.recording == action ? options.stopRecording() : options.record(action) } label: {
                                Text(verbatim: title(of: action)).monospacedDigit().frame(minWidth: 110)
                            }
                            if options.chosen[action] != nil {
                                Button { options.set(nil, for: action) } label: { Image(systemName: "xmark.circle.fill") }
                                    .buttonStyle(.borderless)
                                    .accessibilityLabel("Remove shortcut")
                            }
                        }
                    } label: {
                        Text(verbatim: action.name)
                        if let problem = options.problems[action] { Text(verbatim: problem).foregroundStyle(.red) }
                    }
                }
            } footer: {
                Text("They work from any app. PetNotch only finds out about these key combinations, not what you type.")
                    .foregroundStyle(.secondary)
            }
        }
        .onDisappear { options.stopRecording() }
    }

    private func title(of action: Hotkeys.Action) -> String {
        if options.recording == action { return String(localized: "Type it…") }
        return options.chosen[action]?.symbols ?? String(localized: "Record")
    }
}
