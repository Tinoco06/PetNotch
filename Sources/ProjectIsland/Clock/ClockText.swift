import SwiftUI

/// Lo que marca un reloj: quieto, hasta un instante o desde él.
enum ClockReading: Equatable {
    typealias Instant = ContinuousClock.Instant

    case still(Duration)
    case until(Instant)
    case since(Instant)

    func value(at now: Instant) -> TimeInterval {
        let value = switch self {
        case .still(let value): value
        case .until(let end): end - now
        case .since(let start): now - start
        }
        return max(0, value / Duration.seconds(1))
    }

    /// Cuándo marcará ese valor. `nil` si está quieto.
    func instant(of value: TimeInterval) -> Instant? {
        switch self {
        case .still: nil
        case .until(let end): end - .seconds(value)
        case .since(let start): start + .seconds(value)
        }
    }
}

/// Cómo se escribe el tiempo y cuándo cambia el texto.
///
/// Cada cambio de dibujo gasta, así que lo que está siempre a la vista solo lleva segundos en el
/// último minuto de una cuenta atrás o en el primero de un cronómetro.
nonisolated struct ClockFormat {
    enum Direction { case down, up }

    var counts = Direction.down
    /// Con segundos siempre. Para lo que se mira un momento.
    var isPrecise: Bool

    /// Absorbe el error de restar fechas: al llegar justo a 24:00 no debe leerse 24:01.
    private static let slack = 0.01

    /// "25 min", "0:59", "24:13" o "1:05:00".
    func text(_ value: TimeInterval) -> String {
        let seconds = wholeSeconds(value)
        guard showsSeconds(seconds) else { return "\(counts == .down ? (seconds + 59) / 60 : seconds / 60) min" }
        let tail = String(format: "%02d", seconds % 60)
        guard seconds >= 3600 else { return "\(seconds / 60):\(tail)" }
        return "\(seconds / 3600):\(String(format: "%02d", seconds / 60 % 60)):\(tail)"
    }

    /// Qué valor tendrá cuando el texto cambie. `nil` si una cuenta atrás ya ha terminado.
    func nextChange(after value: TimeInterval) -> TimeInterval? {
        let seconds = wholeSeconds(value)
        switch counts {
        case .down:
            guard seconds > 0 else { return nil }
            return TimeInterval(showsSeconds(seconds) ? seconds - 1 : ((seconds + 59) / 60 - 1) * 60)
        case .up:
            return TimeInterval(showsSeconds(seconds) ? seconds + 1 : (seconds / 60 + 1) * 60)
        }
    }

    private func showsSeconds(_ seconds: Int) -> Bool { isPrecise || (counts == .down ? seconds <= 60 : seconds < 60) }

    /// Lo que falta va hacia arriba: mientras quede algo, no pone cero. Lo que ha pasado, hacia abajo.
    private func wholeSeconds(_ value: TimeInterval) -> Int {
        max(0, counts == .down ? Int((value - Self.slack).rounded(.up)) : Int(value + Self.slack))
    }
}

/// El tiempo de un reloj. Se despierta solo cuando cambia el texto, y solo mientras está a la vista.
///
/// `TimelineView` con esos mismos instantes despertaba 20 veces por segundo: un 1,1 % de CPU.
struct ClockText: View {
    let reading: ClockReading
    let format: ClockFormat
    /// Cambia para volver a escribir el texto.
    @State private var tick = 0

    var body: some View {
        // Leerlo es lo que hace que la vista se rehaga.
        let _ = tick
        Text(verbatim: format.text(reading.value(at: .now)))
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
            .task(id: reading) {
                while let next = format.nextChange(after: reading.value(at: .now)), let instant = reading.instant(of: next) {
                    try? await Task.sleep(until: instant, tolerance: .milliseconds(20), clock: .continuous)
                    guard !Task.isCancelled else { return }
                    self.tick &+= 1
                }
            }
    }
}
