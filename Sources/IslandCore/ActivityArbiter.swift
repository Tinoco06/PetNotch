/// Decide qué actividad se ve cuando hay varias.
///
/// Gana la de mayor prioridad y, a igualdad, la más reciente. Al caducar una temporal vuelve
/// la que hubiera debajo. Publicar de nuevo el mismo `id` la renueva: no se apila.
public struct ActivityArbiter: Sendable {
    public typealias Instant = ContinuousClock.Instant

    private struct Entry: Sendable {
        let activity: Activity
        /// `nil` si no caduca, o si está esperando a que alguien la vea.
        var expires: Instant?
    }

    /// Por orden de llegada: la última es la más reciente.
    private var entries: [Entry] = []
    /// En modo concentración, lo pasajero no se ve. Sigue contando su tiempo: al salir no se acumula.
    public var hidesTransient = false
    /// Si la isla se puede ver. Lo cambia `setSeen(_:at:)`.
    private var isSeen = true

    public init() {}

    public var current: Activity? {
        // `max` se queda con el primero de los iguales. Al revés, ese es el más reciente.
        entries.reversed()
            .filter { !(hidesTransient && $0.activity.priority == .transient) }
            .max { $0.activity.priority < $1.activity.priority }?.activity
    }

    /// Cuándo hay que volver a llamar a `expire(at:)`. `nil` si nada caduca.
    public var nextExpiry: Instant? {
        entries.compactMap(\.expires).min()
    }

    public mutating func post(_ activity: Activity, at now: Instant) {
        end(activity.id)
        let waits = !isSeen && activity.waitsToBeSeen
        entries.append(Entry(activity: activity, expires: waits ? nil : activity.duration.map { now + $0 }))
    }

    /// Lo que espera a ser visto deja de contar su tiempo mientras no se ve, y al volver lo tiene entero.
    public mutating func setSeen(_ seen: Bool, at now: Instant) {
        guard seen != isSeen else { return }
        isSeen = seen
        for i in entries.indices where entries[i].activity.waitsToBeSeen {
            entries[i].expires = seen ? entries[i].activity.duration.map { now + $0 } : nil
        }
    }

    public mutating func end(_ id: Activity.ID) {
        entries.removeAll { $0.activity.id == id }
    }

    public mutating func endAll(from module: String) {
        entries.removeAll { $0.activity.module == module }
    }

    public mutating func expire(at now: Instant) {
        entries.removeAll { entry in entry.expires.map { $0 <= now } ?? false }
    }
}
