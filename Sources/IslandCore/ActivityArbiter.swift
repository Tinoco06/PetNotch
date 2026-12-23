/// Decide qué actividad se ve cuando hay varias.
///
/// Gana la de mayor prioridad y, a igualdad, la más reciente. Al caducar una temporal vuelve
/// la que hubiera debajo. Publicar de nuevo el mismo `id` la renueva: no se apila.
public struct ActivityArbiter: Sendable {
    public typealias Instant = ContinuousClock.Instant

    private struct Entry: Sendable {
        let activity: Activity
        let expires: Instant?
    }

    /// Por orden de llegada: la última es la más reciente.
    private var entries: [Entry] = []

    public init() {}

    public var current: Activity? {
        // `max` se queda con el primero de los iguales. Al revés, ese es el más reciente.
        entries.reversed().max { $0.activity.priority < $1.activity.priority }?.activity
    }

    /// Cuándo hay que volver a llamar a `expire(at:)`. `nil` si nada caduca.
    public var nextExpiry: Instant? {
        entries.compactMap(\.expires).min()
    }

    public mutating func post(_ activity: Activity, at now: Instant) {
        end(activity.id)
        entries.append(Entry(activity: activity, expires: activity.duration.map { now + $0 }))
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
