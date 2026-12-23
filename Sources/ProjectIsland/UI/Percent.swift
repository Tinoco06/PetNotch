/// Porcentajes como se escriben y se leen en español.
enum Percent {
    /// "45 %", con un espacio que no se parte.
    static func text(_ fraction: Double) -> String { "\(value(fraction))\u{00A0}%" }
    static func spoken(_ fraction: Double) -> String { "\(value(fraction)) por ciento" }

    private static func value(_ fraction: Double) -> Int { Int((fraction * 100).rounded()) }
}
