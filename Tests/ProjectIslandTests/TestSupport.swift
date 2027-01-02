import CoreGraphics
import Foundation
import IslandCore
import Testing

/// Espera a que se cumpla algo que depende del reloj. Una espera fija fallaría a veces: las demás
/// pruebas comparten el hilo principal y lo retrasan. Por eso el límite cuenta turnos de ese hilo, y
/// no segundos: si está ocupado, tampoco avanza lo que se espera.
func eventually(
    within limit: Duration = .seconds(5), sourceLocation: SourceLocation = #_sourceLocation, _ condition: () -> Bool
) async throws {
    var turns = Int(limit / .milliseconds(5))
    while !condition() {
        turns -= 1
        try #require(turns > 0, "No ha ocurrido a tiempo", sourceLocation: sourceLocation)
        try await Task.sleep(for: .milliseconds(5))
    }
}

/// Notch de una pantalla inventada, muy lejos de las reales: nada de esto se llega a ver.
func farAway() throws -> NotchGeometry {
    try #require(NotchGeometry(ScreenMetrics(
        frame: CGRect(x: -30_000, y: 0, width: 1710, height: 1107), topInset: 33,
        leftAuxWidth: 763, rightAuxWidth: 762, scale: 2
    )))
}

/// La de un MacBook Neo, que no tiene notch, también muy lejos.
func farAwayWithoutNotch(menuBarHeight: CGFloat = 31) throws -> NotchGeometry {
    try #require(NotchGeometry.choose(from: [ScreenMetrics(
        frame: CGRect(x: -30_000, y: 0, width: 1408, height: 881), topInset: 0, leftAuxWidth: nil, rightAuxWidth: nil, scale: 2
    )], menuBarHeight: menuBarHeight))
}

/// Ajustes en memoria. Un `UserDefaults` normal dejaría un archivo en ~/Library/Preferences por
/// cada prueba, aunque se borre su contenido.
///
/// `@unchecked`: cada prueba tiene el suyo y lo usa solo desde el hilo principal.
nonisolated final class MemoryDefaults: UserDefaults, @unchecked Sendable {
    private var values: [String: Any] = [:]

    init() {
        // Sin nombre no abre ningún archivo propio.
        super.init(suiteName: nil)!
    }

    override func object(forKey key: String) -> Any? { values[key] }
    override func string(forKey key: String) -> String? { values[key] as? String }
    override func bool(forKey key: String) -> Bool { values[key] as? Bool ?? false }
    override func set(_ value: Any?, forKey key: String) { values[key] = value }
    override func set(_ value: Bool, forKey key: String) { values[key] = value }
}
