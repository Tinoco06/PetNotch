import Foundation

/// Algo que recordar a una hora.
///
/// Guarda la hora de la pared y no un instante: si cambias de país, el de las nueve sigue siendo a las
/// nueve.
struct Reminder: Codable, Equatable, Identifiable {
    /// Las mismas opciones que en Windows.
    enum Repetition: String, Codable, CaseIterable {
        case once, daily, weekdays, weekly
    }

    static let longest = 120

    var id = UUID()
    let text: String
    private(set) var time: DateComponents
    let repetition: Repetition

    /// - Parameter date: con `weekdays`, si cae en fin de semana pasa al siguiente día laborable.
    init(text: String, date: Date, repetition: Repetition = .once, calendar: Calendar = .wall) {
        self.text = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.longest))
        self.repetition = repetition
        time = calendar.dateComponents(Self.parts, from: repetition == .weekdays ? calendar.workday(from: date) : date)
    }

    private static let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute]

    func date(in calendar: Calendar = .wall) -> Date { calendar.date(from: time) ?? .distantFuture }

    /// La siguiente vez después de un instante. `nil` si no se repite.
    func following(_ now: Date, calendar: Calendar = .wall) -> Reminder? {
        guard repetition != .once else { return nil }
        var match = DateComponents(hour: time.hour, minute: time.minute)
        if repetition == .weekly { match.weekday = calendar.component(.weekday, from: date(in: calendar)) }
        // Las horas que se saltan al cambiar la hora pasan a la siguiente que existe.
        guard var next = calendar.nextDate(after: now, matching: match, matchingPolicy: .nextTime) else { return nil }
        if repetition == .weekdays { next = calendar.workday(from: next) }
        var reminder = self
        reminder.time = calendar.dateComponents(Self.parts, from: next)
        // La hora elegida, aunque ese día no exista: al siguiente vuelve a ser la de siempre.
        (reminder.time.hour, reminder.time.minute) = (time.hour, time.minute)
        return reminder
    }
}

extension Calendar {
    /// El de la pared: el nuestro, con la hora y el fin de semana de este país.
    static var wall: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = .current
        calendar.timeZone = .current
        return calendar
    }

    /// Ese día a esa hora, o el siguiente que no sea fin de semana.
    func workday(from date: Date) -> Date {
        var day = date
        while isDateInWeekend(day), let next = self.date(byAdding: .day, value: 1, to: day) { day = next }
        return day
    }
}

/// Los recordatorios del usuario. No usa relojes: recibe la hora.
struct ReminderList: Codable, Equatable {
    /// Como en Windows. Más ya no se podrían manejar desde una tarjeta.
    static let capacity = 50

    /// Por orden de hora.
    private(set) var upcoming: [Reminder] = []
    /// Los que ya han sonado y nadie ha dado por hechos. El último, primero.
    private(set) var rung: [Reminder] = []

    var isFull: Bool { upcoming.count >= Self.capacity }

    mutating func add(_ reminder: Reminder) {
        guard !isFull, !reminder.text.isEmpty else { return }
        upcoming.append(reminder)
        sort()
    }

    mutating func remove(_ id: Reminder.ID) { upcoming.removeAll { $0.id == id } }

    /// Aparta los que tocan ya, y deja preparada la próxima vez de los que se repiten.
    mutating func takeDue(at now: Date, calendar: Calendar = .wall) -> [Reminder] {
        let due = upcoming.filter { $0.date(in: calendar) <= now }
        guard !due.isEmpty else { return [] }
        upcoming.removeAll { reminder in due.contains { $0.id == reminder.id } }
        upcoming += due.compactMap { $0.following(now, calendar: calendar) }
        sort()
        // El de ayer que se repite hoy es el mismo: no se acumula.
        rung.removeAll { old in due.contains { $0.id == old.id } }
        rung = Array((due.reversed() + rung).prefix(Self.capacity))
        return due
    }

    /// Hecho.
    mutating func finish(_ id: Reminder.ID) { rung.removeAll { $0.id == id } }

    /// Que vuelva a sonar más tarde. Si se repite, su próxima vez no cambia.
    mutating func snooze(_ id: Reminder.ID, until date: Date, calendar: Calendar = .wall) {
        guard let reminder = rung.first(where: { $0.id == id }) else { return }
        finish(id)
        add(Reminder(text: reminder.text, date: date, calendar: calendar))
    }

    private mutating func sort() { upcoming.sort { $0.date() < $1.date() } }
}
