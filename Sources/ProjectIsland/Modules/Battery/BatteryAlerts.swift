/// Decide qué cambios de la batería merecen un aviso. macOS informa muy a menudo; casi nunca hay
/// nada que contar.
struct BatteryAlerts {
    enum Alert: Equatable {
        case pluggedIn
        case unplugged
        /// Ha bajado hasta este umbral.
        case low(Int)
    }

    static let thresholds = [20, 10]

    private var last: BatteryReading?
    /// Umbrales ya avisados. Se olvidan al conectar el cargador.
    private var notified: Set<Int> = []

    mutating func update(_ reading: BatteryReading) -> Alert? {
        defer { last = reading }
        let reached = Set(Self.thresholds.filter { reading.percent <= $0 })

        if reading.isPluggedIn {
            notified = []
            return last?.isPluggedIn == false ? .pluggedIn : nil
        }
        // Al arrancar o al quitar el cargador, lo que ya estaba bajo no es una novedad.
        guard let last, !last.isPluggedIn else {
            notified = reached
            return last == nil ? nil : .unplugged
        }
        let new = reached.subtracting(notified)
        notified.formUnion(reached)
        return new.min().map(Alert.low)
    }
}
