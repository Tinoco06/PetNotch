import AppKit
import Carbon.HIToolbox
import IslandCore
@testable import ProjectIsland
import Testing

@Suite("Atajos de teclado")
struct ShortcutTests {
    @Test("Hacen falta dos modificadores, salvo con las teclas de función")
    func validity() {
        #expect(Shortcut(key: UInt16(kVK_ANSI_N), modifiers: []) == nil)
        #expect(Shortcut(key: UInt16(kVK_ANSI_C), modifiers: .command) == nil)
        #expect(Shortcut(key: UInt16(kVK_ANSI_N), modifiers: .option) == nil)
        #expect(Shortcut(key: UInt16(kVK_ANSI_N), modifiers: [.shift, .capsLock]) == nil)
        #expect(Shortcut(key: UInt16(kVK_ANSI_N), modifiers: [.control, .option]) != nil)
        #expect(Shortcut(key: UInt16(kVK_F6), modifiers: []) != nil)
    }

    @Test("Se escriben como en los menús, y no cuenta el bloqueo de mayúsculas")
    func symbols() throws {
        let space = try #require(Shortcut(key: UInt16(kVK_Space), modifiers: [.command, .shift, .option, .control, .capsLock]))
        #expect(space.symbols == "⌃⌥⇧⌘Space")
        #expect(space == Shortcut(key: UInt16(kVK_Space), modifiers: [.command, .shift, .option, .control]))
        #expect(Shortcut(key: UInt16(kVK_F19), modifiers: .control)?.symbols == "⌃F19")
        #expect(Shortcut(key: UInt16(kVK_LeftArrow), modifiers: [.control, .command])?.symbols == "⌃⌘←")
        // La letra depende del teclado de quien pruebe, pero siempre hay una.
        let letter = try #require(Shortcut(key: UInt16(kVK_ANSI_N), modifiers: [.control, .option]))
        #expect(letter.symbols.count == 3 && !letter.symbols.hasSuffix("?"))
    }

    @Test("Reconoce los que ya usa macOS")
    func taken() throws {
        var list: Unmanaged<CFArray>?
        #expect(CopySymbolicHotKeys(&list) == noErr)
        let keys = try #require(list?.takeRetainedValue() as? [[String: Any]])
        let flags: [(Int, NSEvent.ModifierFlags)] = [(controlKey, .control), (optionKey, .option), (shiftKey, .shift), (cmdKey, .command)]
        let used = keys.compactMap { entry -> Shortcut? in
            guard entry[kHISymbolicHotKeyEnabled as String] as? Bool == true, let code = entry[kHISymbolicHotKeyCode as String] as? Int,
                  let modifiers = entry[kHISymbolicHotKeyModifiers as String] as? Int, (0..<128).contains(code) else { return nil }
            return Shortcut(key: UInt16(code), modifiers: flags.reduce(into: []) { if modifiers & $1.0 != 0 { $0.insert($1.1) } })
        }
        // Son más de cien, y cada una repasa la lista entera: con unas pocas basta.
        for shortcut in used.prefix(8) { #expect(shortcut.isTakenByMacOS, "\(shortcut.symbols)") }
        #expect(try #require(Shortcut(key: UInt16(kVK_F19), modifiers: [.control, .option, .shift, .command])).isTakenByMacOS == false)
    }

    /// Uno que nadie usa, por si alguien está trabajando mientras se prueba.
    private func unlikely(_ key: Int) throws -> Shortcut {
        try #require(Shortcut(key: UInt16(key), modifiers: [.control, .option, .shift, .command]))
    }

    /// Lo que manda macOS al pulsarlo.
    private func press(_ index: UInt32, signature: OSType = 0x5045_544E) throws -> OSStatus {
        var event: EventRef?
        #expect(CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0, 0, &event) == noErr)
        var id = EventHotKeyID(signature: signature, id: index)
        SetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), MemoryLayout<EventHotKeyID>.size, &id)
        defer { ReleaseEvent(event) }
        return SendEventToEventTarget(event, GetEventDispatcherTarget())
    }

    @Test("Se registran sin permiso, cada uno hace lo suyo y los de otros no se tocan")
    func registering() throws {
        var pressed: [Hotkeys.Action] = []
        let hotkeys = Hotkeys { pressed.append($0) }
        let first = try unlikely(kVK_F18), second = try unlikely(kVK_F19)
        #expect(hotkeys.set(first, for: .panel))
        #expect(hotkeys.set(second, for: .focusMode))
        // El mismo no puede hacer dos cosas.
        #expect(!hotkeys.set(first, for: .reminder))
        #expect(try press(0) == noErr)
        #expect(try press(2) == noErr)
        #expect(pressed == [.panel, .focusMode])
        #expect(try press(0, signature: 1) != noErr)
        #expect(try press(77) == noErr)
        #expect(pressed.count == 2)
        // Al quitarlo queda libre.
        hotkeys.set(nil, for: .panel)
        #expect(hotkeys.set(first, for: .reminder))
        for action in Hotkeys.Action.allCases { hotkeys.set(nil, for: action) }
    }

    @Test("Se recuerdan, y uno que no vale deja el que había y dice por qué")
    func options() throws {
        let settings = SettingsStore(defaults: MemoryDefaults()), hotkeys = Hotkeys { _ in }
        let options = ShortcutOptions(settings: settings, hotkeys: hotkeys)
        let first = try unlikely(kVK_F16), second = try unlikely(kVK_F17)
        #expect(options.chosen.isEmpty)
        options.set(first, orExplain: .panel)
        options.set(first, orExplain: .reminder)
        #expect(options.chosen == [.panel: first] && options.problems[.reminder] != nil)
        options.set(nil, orExplain: .panel)
        #expect(options.chosen[.panel] != nil && options.problems[.panel] != nil)
        options.set(second, orExplain: .reminder)
        #expect(options.problems[.reminder] == nil)

        // Grabando no actúa ninguno, así que otra app podría registrarlos.
        options.record(.focusMode)
        let other = Hotkeys { _ in }
        #expect(other.set(first, for: .panel))
        other.set(nil, for: .panel)
        #expect(options.recording == .focusMode)
        // Cerrar Ajustes a mitad los devuelve todos.
        options.stopRecording()
        #expect(options.recording == nil)
        #expect(!other.set(first, for: .panel))

        // Lo que se teclea mientras se graba, o Escape para dejarlo.
        func key(_ code: Int, _ text: String, _ flags: NSEvent.ModifierFlags) throws -> NSEvent {
            try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0, context: nil, characters: text,
                charactersIgnoringModifiers: text, isARepeat: false, keyCode: UInt16(code)
            ))
        }
        options.record(.focusMode)
        options.typed(try key(kVK_Escape, "\u{1B}", []))
        #expect(options.recording == nil && options.chosen[.focusMode] == nil && options.problems[.focusMode] == nil)
        options.record(.focusMode)
        options.typed(try key(kVK_F15, "", [.control, .option, .shift, .command]))
        let recorded = try unlikely(kVK_F15)
        #expect(options.recording == nil && options.chosen[.focusMode] == recorded)
        options.set(nil, for: .focusMode)

        for action in Hotkeys.Action.allCases { hotkeys.set(nil, for: action) }
        let next = ShortcutOptions(settings: settings, hotkeys: hotkeys)
        #expect(next.chosen == [.panel: first, .reminder: second])
        next.set(nil, for: .panel)
        next.set(nil, for: .reminder)
        #expect(ShortcutOptions(settings: settings, hotkeys: hotkeys).chosen.isEmpty)
    }
}

@Suite("La isla desde el teclado")
struct KeyboardIslandTests {
    private final class Desk { var isFullScreen = false, hasKeyboard = false }
    private let desk = Desk()
    private let island: IslandController
    private let modules: ModuleRegistry

    init() throws {
        let desk = desk
        // Como hace macOS: a pantalla completa solo se ven las ventanas que lo piden.
        let island = IslandController(
            sight: { !desk.isFullScreen || $0.collectionBehavior.contains(.fullScreenAuxiliary) ? .clear : .gone },
            keyboard: Keyboard(
                take: { $0.acceptsKeyboard = true; desk.hasKeyboard = true }, giveBack: { $0.acceptsKeyboard = false; desk.hasKeyboard = false }
            )
        )
        self.island = island
        modules = ModuleRegistry(
            settings: SettingsStore(defaults: MemoryDefaults()),
            context: ModuleContext(
                post: { island.post($0) }, end: { island.end($0) },
                keyboard: KeyboardAccess(take: { island.takeKeyboard(lost: $0) }, giveBack: { island.giveBackKeyboard() })
            ),
            endAll: { island.endAll(module: $0) }
        )
        island.modules = modules
        island.followsPointer = false
        island.update(try farAway(), isDisplayAwake: true)
        modules.startEnabled()
    }

    private func press(_ character: Int, in panel: NSWindow) throws {
        panel.sendEvent(try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber, context: nil,
            characters: String(UnicodeScalar(UInt32(character))!), charactersIgnoringModifiers: String(UnicodeScalar(UInt32(character))!),
            isARepeat: false, keyCode: 0
        )))
    }

    @Test("Se abre con el teclado, las flechas pasan de página y Escape la cierra y lo devuelve")
    func navigation() throws {
        defer { modules.stopAll() }
        island.toggleFromKeyboard()
        #expect(island.model.phase == .expanded && desk.hasKeyboard)
        let pages = island.model.pages
        #expect(pages.count >= 2 && island.model.page == pages[0])
        try press(NSRightArrowFunctionKey, in: island.panel)
        #expect(island.model.page == pages[1])
        for _ in 0..<5 { try press(NSRightArrowFunctionKey, in: island.panel) }
        #expect(island.model.page == pages.last)
        try press(NSLeftArrowFunctionKey, in: island.panel)
        #expect(island.model.page == pages[pages.count - 2])
        try press(0x1B, in: island.panel)
        #expect(island.model.phase == .idle && !desk.hasKeyboard)
        // El mismo atajo abre y cierra.
        island.toggleFromKeyboard()
        island.toggleFromKeyboard()
        #expect(island.model.phase == .idle && !desk.hasKeyboard)
    }

    @Test("El de los recordatorios deja listo para escribir")
    func reminder() throws {
        defer { modules.stopAll() }
        let reminders = try #require(modules.module(RemindersModule.self))
        island.openFromKeyboard(on: .focus) { reminders.model.edit(true) }
        #expect(island.model.page == .focus && reminders.model.isEditing && desk.hasKeyboard)
        island.send(.dismiss)
        #expect(!reminders.model.isEditing && !desk.hasKeyboard)
    }

    @Test("Sobre una app a pantalla completa aparece, y al cerrarla vuelve a esconderse")
    func fullScreen() async throws {
        defer { modules.stopAll() }
        desk.isFullScreen = true
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        #expect(island.model.phase == .hidden)
        island.toggleFromKeyboard()
        #expect(island.model.phase == .expanded)
        island.toggleFromKeyboard()
        #expect(!island.model.phase.isOpen)
        try await eventually { island.model.phase == .hidden }
        #expect(island.panel.collectionBehavior.contains(.fullScreenNone))
    }

    @Test("Con la pantalla apagada no hace nada, ni lo deja para después")
    func asleep() throws {
        defer { modules.stopAll() }
        island.update(try farAway(), isDisplayAwake: false)
        island.toggleFromKeyboard()
        island.update(try farAway(), isDisplayAwake: true)
        #expect(island.model.phase == .idle)
    }

    @Test("El del modo concentración dice cómo ha quedado")
    func focusMode() async throws {
        defer { modules.stopAll() }
        for isOn in [true, false] {
            island.toggleFocusMode()
            #expect(island.model.isFocusMode == isOn)
            guard case .compact("island.focus", _) = island.model.content else { Issue.record("Debería verse"); return }
        }
        try await eventually { island.model.phase == .idle }
    }
}
