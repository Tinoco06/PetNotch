import Foundation
import Testing

/// El inglés está en el código y hace de clave. El español, en `Resources/es.lproj`.
@Suite("Idiomas")
struct LocalizationTests {
    private static let root = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../..").standardizedFileURL

    /// Lo que va detrás de esto no se lee en pantalla, o no se traduce.
    private static let notShown: Set<Substring> = ["verbatim: ", "systemImage: ", "symbol: ", "id: ", "keyEquivalent: "]

    private func translations() throws -> [String: String] {
        let file = Self.root.appending(path: "Resources/es.lproj/Localizable.strings")
        return try #require(NSDictionary(contentsOf: file) as? [String: String])
    }

    /// Los textos entre comillas de cada línea, con `%` en lugar de cada valor.
    private func literals(where isIncluded: (String) -> Bool) throws -> Set<String> {
        let sources = Self.root.appending(path: "Sources")
        let files = try FileManager.default.subpathsOfDirectory(atPath: sources.path).filter { $0.hasSuffix(".swift") }
        var found: Set<String> = []
        for file in files {
            for line in try String(contentsOf: sources.appending(path: file), encoding: .utf8).split(separator: "\n") {
                let code = line.trimmingCharacters(in: .whitespaces)
                guard !code.hasPrefix("//"), isIncluded(code) else { continue }
                let plain = code.replacing(/\\\((?:[^()]|\([^()]*\))*\)/, with: "%")
                for match in plain.matches(of: /(\w+: )?"([^"]*)"/) where !Self.notShown.contains(match.1 ?? "") {
                    found.insert(String(match.2))
                }
            }
        }
        return found
    }

    /// `"%@ is empty."` y `"\(name) is empty."` son el mismo texto.
    private func normalized(_ key: String) -> String {
        key.replacing(/%(@|lld|d)/, with: "%").replacing("%%", with: "%")
    }

    @Test("Todo lo que se lee en pantalla está traducido")
    func complete() throws {
        let known = Set(try translations().keys.map(normalized))
        let shown = try literals {
            $0.contains(/String\(localized:|\b(Text|Button|Toggle|Picker|LabeledContent|accessibilityLabel)\(/)
        }
        #expect(shown.count > 40)
        #expect(shown.subtracting(known) == [])
    }

    @Test("Lo que lee macOS del Info.plist también está en español")
    func infoPlist() throws {
        let info = try #require(NSDictionary(contentsOf: Self.root.appending(path: "Resources/Info.plist")) as? [String: Any])
        let spanish = try #require(NSDictionary(contentsOf: Self.root.appending(path: "Resources/es.lproj/InfoPlist.strings")) as? [String: String])
        // Sin la explicación, macOS cerraría la app al pedir el permiso.
        let shown = Set(info.keys.filter { $0.hasSuffix("UsageDescription") })
        #expect(shown == ["NSAppleEventsUsageDescription", "NSMicrophoneUsageDescription"] && Set(spanish.keys) == shown)
    }

    @Test("No sobra ninguna traducción")
    func noLeftovers() throws {
        let used = try literals { _ in true }
        #expect(Set(try translations().keys.map(normalized)).subtracting(used) == [])
    }

    @Test("Las traducciones llevan los mismos valores y en el mismo orden")
    func placeholders() throws {
        for (key, value) in try translations() {
            let pattern = /%(@|lld|d|%)/
            #expect(key.matches(of: pattern).map(\.output.0) == value.matches(of: pattern).map(\.output.0), "\(key)")
            #expect(!value.isEmpty)
        }
    }
}
