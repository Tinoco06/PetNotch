/// Lo que puede estar haciendo una mascota. Siempre una sola cosa.
///
/// Cada estado se dibuja con el clip del mismo nombre del manifiesto.
public enum PetState: String, Sendable, CaseIterable, Codable {
    case idle, walk, play, react, sleep
    /// Con prisa, para esconderse cuando se abre la isla. Sin clip propio, usa el de andar más rápido.
    case run
    /// No se ve: descansa tras el notch, o no hay dónde ponerla. No se anima nada.
    case hidden
    /// Con la música. Quien no tenga clip propio no baila.
    case dance
    /// Para F8 (arrastre). Nunca se entra sin un clip con su nombre.
    case dragged

    /// Lo que está haciendo solo se interrumpe por algo de más prioridad.
    var priority: Int {
        switch self {
        case .idle: 0
        case .sleep: 1
        case .walk: 2
        case .play: 3
        case .dance: 4
        case .react: 5
        case .run: 6
        case .hidden: 7
        case .dragged: 8
        }
    }
}

public enum PetFacing: Sendable, Equatable {
    case left, right
}

/// Lo que hay que dibujar a partir de ahora.
public struct PetAction: Sendable, Equatable {
    public var state: PetState
    public var facing: PetFacing
    /// Adónde va, si se mueve.
    public var move: Move?

    public struct Move: Sendable, Equatable {
        /// En píxeles de arte desde el centro del notch.
        public var destination: Int
        public var duration: Duration
        /// Desde dónde sale, si no es donde estaba. Solo tras el notch, donde el salto no se ve: así
        /// no anda por donde nadie la mira.
        public var from: Int?

        public init(destination: Int, duration: Duration, from: Int? = nil) {
            self.destination = destination
            self.duration = duration
            self.from = from
        }
    }

    public init(state: PetState, facing: PetFacing, move: Move? = nil) {
        self.state = state
        self.facing = facing
        self.move = move
    }
}
