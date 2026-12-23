/// Cuánto se mueve la mascota. Se elige en el menú.
public enum PetActivity: String, Sendable, CaseIterable {
    case quiet, normal, active

    /// Multiplica las ganas de moverse y lo que aguanta despierta, y divide lo que duerme.
    var factor: Double {
        switch self {
        case .quiet: 0.5
        case .normal: 1
        case .active: 1.5
        }
    }
}

/// Qué le apetece hacer después de estar quieta un rato.
public struct PetPersonality: Sendable, Equatable {
    /// Pesos del sorteo. No hace falta que sumen 1.
    public var idle: Double
    public var walk: Double
    public var play: Double
    public var sleep: Double

    public init(idle: Double, walk: Double, play: Double, sleep: Double) {
        self.idle = idle
        self.walk = walk
        self.play = play
        self.sleep = sleep
    }

    /// Curioso, juguetón, tranquilo y bastante perezoso: sale, anda un poco y se duerme. Dormido y
    /// escondido casi no gasta, así que estos pesos deciden también el consumo.
    public static let standard = PetPersonality(idle: 0.35, walk: 0.25, play: 0.10, sleep: 0.30)

    /// Sortea lo siguiente. Lo último pesa un tercio, y nada sale tres veces seguidas.
    func next(
        after history: [PetState],
        activity: PetActivity,
        canMove: Bool,
        using random: inout some RandomNumberGenerator
    ) -> PetState {
        let movement = canMove ? activity.factor : 0
        var options: [(state: PetState, weight: Double)] = [
            (.idle, idle), (.walk, walk * movement), (.play, play * movement), (.sleep, sleep),
        ]
        if let last = history.last, let i = options.firstIndex(where: { $0.state == last }) {
            options[i].weight = history.suffix(2) == [last, last] ? 0 : options[i].weight / 3
        }
        let total = options.reduce(0) { $0 + $1.weight }
        guard total > 0 else { return .idle }
        var draw = Double.random(in: 0..<total, using: &random)
        for option in options {
            if draw < option.weight { return option.state }
            draw -= option.weight
        }
        return .idle
    }
}
