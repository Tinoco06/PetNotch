import AppKit
import Carbon.HIToolbox

/// Una combinación de teclas.
struct Shortcut: Codable, Hashable {
    /// La tecla física. Lo que lleva escrito depende del teclado.
    let key: UInt16
    /// Solo Control, Opción, Mayúsculas y Comando.
    private let flags: UInt

    var modifiers: NSEvent.ModifierFlags { NSEvent.ModifierFlags(rawValue: flags) }

    /// `nil` si no vale: hacen falta dos modificadores, salvo con las teclas de función. Con uno solo
    /// taparía algo en todas las apps: Comando + C dejaría de copiar, y Opción + N, de escribir la ñ.
    init?(key: UInt16, modifiers: NSEvent.ModifierFlags) {
        let modifiers = modifiers.intersection([.control, .option, .shift, .command])
        let count = [.control, .option, .shift, .command].filter(modifiers.contains).count
        guard count >= 2 || Self.functionKeys[Int(key)] != nil else { return nil }
        self.key = key
        flags = modifiers.rawValue
    }

    /// Como en los menús: "⌃⌥⇧⌘N".
    var symbols: String {
        let signs: [(NSEvent.ModifierFlags, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
        return signs.filter { modifiers.contains($0.0) }.map(\.1).joined() + keyName
    }

    var carbonModifiers: UInt32 {
        let codes: [(NSEvent.ModifierFlags, Int)] = [(.control, controlKey), (.option, optionKey), (.shift, shiftKey), (.command, cmdKey)]
        return UInt32(codes.filter { modifiers.contains($0.0) }.reduce(0) { $0 | $1.1 })
    }

    /// Si macOS la usa para algo, como Spotlight. Registrarla no daría error, pero no llegaría nunca.
    var isTakenByMacOS: Bool {
        var list: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&list) == noErr, let keys = list?.takeRetainedValue() as? [[String: Any]] else { return false }
        return keys.contains {
            $0[kHISymbolicHotKeyEnabled as String] as? Bool == true
                && $0[kHISymbolicHotKeyCode as String] as? Int == Int(key)
                // Trae también marcas internas, como la de las teclas de función.
                && ($0[kHISymbolicHotKeyModifiers as String] as? Int).map { UInt32($0) & Self.allCarbon } == carbonModifiers
        }
    }

    private static let allCarbon = UInt32(controlKey | optionKey | shiftKey | cmdKey)

    // MARK: Nombre de la tecla

    private var keyName: String {
        if let name = Self.functionKeys[Int(key)] ?? Self.named[Int(key)] { return name }
        return Self.character(for: key)?.uppercased() ?? "?"
    }

    private static let functionKeys: [Int: String] = Dictionary(uniqueKeysWithValues: [
        kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10, kVK_F11, kVK_F12, kVK_F13, kVK_F14,
        kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20,
    ].enumerated().map { ($1, "F\($0 + 1)") })

    private static let named: [Int: String] = [
        kVK_Space: String(localized: "Space"),
        kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦", kVK_Escape: "⎋",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓", kVK_Home: "↖", kVK_End: "↘",
        kVK_PageUp: "⇞", kVK_PageDown: "⇟",
    ]

    /// Lo que escribe esa tecla, sin modificadores, con el teclado elegido.
    private static func character(for key: UInt16) -> String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        var dead: UInt32 = 0, length = 0, characters = [UniChar](repeating: 0, count: 4)
        let status = data.withUnsafeBytes { bytes in
            guard let layout = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return OSStatus(paramErr) }
            return UCKeyTranslate(
                layout, key, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask),
                &dead, characters.count, &length, &characters
            )
        }
        guard status == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: characters, count: length)
    }
}
