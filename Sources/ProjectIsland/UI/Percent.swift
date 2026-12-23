/// Porcentajes como se escriben y se leen en cada idioma: "45%" en inglés y "45 %" en español.
enum Percent {
    static func text(_ fraction: Double) -> String { String(localized: "\(value(fraction))%") }
    static func spoken(_ fraction: Double) -> String { String(localized: "\(value(fraction)) percent") }

    private static func value(_ fraction: Double) -> Int { Int((fraction * 100).rounded()) }
}
