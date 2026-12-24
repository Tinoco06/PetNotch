import Foundation
import Testing

/// Reglas de CLAUDE.md que se pueden comprobar leyendo el código. Cada una evita un fallo real.
@Suite("Reglas del proyecto")
struct ProjectRulesTests {
    static let forbidden: [(pattern: String, reason: String)] = [
        ("ignoresMouseEvents\\s*=", "anula el paso de clics de toda la ventana"),
        ("Bundle\\.module", "se cierra con error en otros Mac"),
        ("TimelineView\\(", "despierta la CPU de 20 a 96 veces por segundo, aunque se le den los instantes"),
        ("\\.onHover", "no detecta la salida del cursor en una ventana en parte transparente"),
        ("addGlobalMonitorForEvents", "captura eventos de otras apps"),
        ("CGEvent\\.tapCreate|CGEventTapCreate", "exige permiso de Accesibilidad"),
        ("AXIsProcessTrusted|CGRequestScreenCaptureAccess|CGRequestPostEventAccess", "pide un permiso de privacidad"),
        ("SCShareableContent\\.(current\\b|excluding|get)", "pide el permiso de grabar la pantalla"),
        ("dlopen|dlsym|NSClassFromString|PrivateFrameworks", "API privada"),
        ("URLSession|NWConnection|CFSocket", "usa la red"),
        ("import SpriteKit", "contradice la decisión D-04"),
        ("try!|as!\\s", "cierra la app si falla"),
        ("\\.screenSaver\\b", "taparía alertas del sistema"),
    ]

    @Test("El código no usa lo que el proyecto prohíbe")
    func forbiddenAPIs() throws {
        let sources = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Sources").standardizedFileURL
        let files = try FileManager.default.subpathsOfDirectory(atPath: sources.path).filter { $0.hasSuffix(".swift") }
        #expect(files.count > 20)

        for file in files {
            let text = try String(contentsOf: sources.appending(path: file), encoding: .utf8)
            for (number, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                let code = line.trimmingCharacters(in: .whitespaces)
                guard !code.hasPrefix("//") else { continue }
                for rule in Self.forbidden {
                    let found = code.range(of: rule.pattern, options: .regularExpression) != nil
                    #expect(!found, "\(file):\(number + 1) \(rule.reason): \(code)")
                }
            }
        }
    }
}
