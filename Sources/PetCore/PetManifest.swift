/// Describe el arte de una mascota: `Resources/Pets/<id>/manifest.json`.
///
/// Con este archivo y sus tiras PNG se cambia el dibujo sin tocar código.
public struct PetManifest: Sendable, Equatable, Codable {
    public var id: String
    public var name: String
    /// Ancho y alto de cada fotograma, en píxeles de arte.
    public var canvas: [Int]
    public var clips: [String: Clip]

    public struct Clip: Sendable, Equatable, Codable {
        /// Tira horizontal de fotogramas, mirando a la derecha.
        public var file: String
        public var frames: Int
        public var fps: Double
        public var loop: Bool
        /// Orden en que se enseñan, desde 0. Sin él, uno detrás de otro. Permite, por ejemplo,
        /// respirar varias veces y parpadear una sin repetir dibujos.
        public var sequence: [Int]?
        /// Píxeles de arte por segundo, en los clips que se desplazan.
        public var speed: Double?
        /// `false` si no se debe reflejar al mirar a la izquierda, por ejemplo porque lleva letras.
        public var mirrors: Bool?
        /// Vueltas que da un clip en bucle antes de quedarse quieto en su primer fotograma. Sin él,
        /// no para. Quieto no gasta nada: ni la app ni macOS dibujan.
        public var laps: Int?

        public init(
            file: String, frames: Int, fps: Double, loop: Bool,
            sequence: [Int]? = nil, speed: Double? = nil, mirrors: Bool? = nil, laps: Int? = nil
        ) {
            self.file = file
            self.frames = frames
            self.fps = fps
            self.loop = loop
            self.sequence = sequence
            self.speed = speed
            self.mirrors = mirrors
            self.laps = laps
        }

        public var order: [Int] { sequence ?? Array(0..<frames) }
        /// Lo que tarda en verse una vez.
        public var duration: Duration { .seconds(Double(order.count) / fps) }
    }

    public init(id: String, name: String, canvas: [Int], clips: [String: Clip]) {
        self.id = id
        self.name = name
        self.canvas = canvas
        self.clips = clips
    }

    public var width: Int { canvas[0] }
    public var height: Int { canvas[1] }

    /// El clip propio de un estado.
    public subscript(state: PetState) -> Clip? { clips[state.rawValue] }

    /// Los que necesita toda mascota.
    public static let required: [PetState] = [.idle, .walk, .play, .react, .sleep]

    /// Comprueba lo que se puede saber sin abrir los PNG. `PetAssetManager` hace el resto.
    public func validate() throws(PetManifestError) {
        guard canvas.count == 2, canvas.allSatisfy({ (1...256).contains($0) }) else {
            throw PetManifestError("El lienzo debe ser [ancho, alto], de 1 a 256.")
        }
        for state in Self.required where self[state] == nil {
            throw PetManifestError("Falta el clip «\(state.rawValue)».")
        }
        for (name, clip) in clips.sorted(by: { $0.key < $1.key }) {
            guard clip.frames > 0, clip.fps > 0, clip.fps <= 60 else {
                throw PetManifestError("«\(name)» necesita algún fotograma y entre 0 y 60 fps.")
            }
            guard !clip.order.isEmpty, clip.order.allSatisfy({ (0..<clip.frames).contains($0) }) else {
                throw PetManifestError("«\(name)» nombra en `sequence` un fotograma que no existe.")
            }
            guard clip.laps ?? 1 > 0 else {
                throw PetManifestError("«\(name)» necesita al menos una vuelta en `laps`.")
            }
            // El nombre se une a una ruta: no puede salir de la carpeta de la mascota.
            guard !clip.file.isEmpty, !clip.file.contains("/"), !clip.file.hasPrefix(".") else {
                throw PetManifestError("«\(name)» tiene un nombre de archivo no válido.")
            }
        }
        guard let speed = self[.walk]?.speed, speed > 0, self[.run]?.speed.map({ $0 > 0 }) ?? true else {
            throw PetManifestError("«walk» y «run» necesitan una velocidad mayor que 0.")
        }
    }
}

public struct PetManifestError: Error, Equatable, CustomStringConvertible {
    public let description: String
    public init(_ description: String) { self.description = description }
}
