/// Algo que un módulo quiere enseñar en la isla. Si se ve o no lo decide `ActivityArbiter`.
public struct Activity: Sendable, Equatable, Identifiable {
    /// De menor a mayor.
    public enum Priority: Int, Sendable, Comparable, CaseIterable {
        /// Sigue ahí mientras dure: un temporizador.
        case ongoing
        /// Aparece y se va: el cargador, al conectarlo.
        case transient
        /// Se impone a lo demás: batería al 10 %.
        case critical

        public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    public let id: String
    /// Módulo que la publica y la dibuja.
    public let module: String
    public let priority: Priority
    /// Tiempo en pantalla. `nil`: hasta que el módulo la retire.
    public let duration: Duration?

    public init(id: String, module: String, priority: Priority, duration: Duration?) {
        self.id = id
        self.module = module
        self.priority = priority
        self.duration = duration
    }
}
