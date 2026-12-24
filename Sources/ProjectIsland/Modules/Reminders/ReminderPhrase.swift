import Foundation

/// Lo que se entiende de una frase como "llamar al dentista mañana a las 9" o "water the plants every
/// monday at 8". Vale en español y en inglés, esté el Mac como esté.
///
/// Las fechas las reconoce macOS, sin red. Aquí se añade lo que no entiende: "en 20 minutos", "at 8",
/// mediodía y las repeticiones.
struct ReminderPhrase: Equatable {
    /// Qué recordar, sin la hora ni las palabras que la rodean.
    var text = ""
    /// `nil` si no dice cuándo.
    var date: Date?
    var repetition = Reminder.Repetition.once

    init(_ phrase: String, now: Date, calendar: Calendar = .wall) {
        // Preparar el detector de fechas tarda 36 ms: que no sea justo al abrir el campo.
        guard phrase.contains(where: { !$0.isWhitespace }) else { return }
        var rest = phrase
        repetition = Self.takeRepetition(from: &rest)
        if let wait = Self.takeWait(from: &rest) {
            date = calendar.date(byAdding: wait, to: now)
        } else if let (found, remaining) = Self.findDate(in: rest, calendar: calendar) {
            date = Self.upcoming(found, after: now, calendar: calendar)
            rest = remaining
        } else if repetition != .once {
            // "Cada día tomar la pastilla": a esta hora, desde mañana.
            date = calendar.date(byAdding: .day, value: 1, to: now)
        }
        text = Self.trimmed(rest)
    }

    // MARK: Repetición

    private static func takeRepetition(from phrase: inout String) -> Reminder.Repetition {
        let weekday = "(?:mondays?|tuesdays?|wednesdays?|thursdays?|fridays?|saturdays?|sundays?|lunes|martes|mi[eé]rcoles|jueves|viernes|s[aá]bados?|domingos?)"
        if take("\\b(?:every weekday|(?:on )?weekdays|entre semana|de lunes a viernes|(?:cada|todos los) d[ií]as? laborables?)\\b", from: &phrase) != nil {
            return .weekdays
        }
        // "Cada lunes" pierde el "cada": el día lo necesita la fecha.
        if take("\\b(?:every|each|cada|todos los)\\s+(?=\(weekday)\\b)", from: &phrase) != nil { return .weekly }
        if take("\\b(?:every week|weekly|cada semana|todas las semanas|semanalmente)\\b", from: &phrase) != nil { return .weekly }
        if take("\\b(?:every ?day|daily|cada d[ií]a|todos los d[ií]as|a diario|diariamente)\\b", from: &phrase) != nil { return .daily }
        return .once
    }

    // MARK: Dentro de un rato

    /// "In 20 minutes", "en 1 hora y 30 min", "dentro de media hora". Al final, "en 45" son minutos.
    private static func takeWait(from phrase: inout String) -> DateComponents? {
        if let groups = take("\\b(?:in|en)\\s+(\\d{1,3})\\s*$", from: &phrase) { return DateComponents(minute: Int(groups[1])) }
        let number = "(\\d{1,3}|an?|one|una?|un|half an|media)"
        let unit = "(minutos?|minutes?|mins?|m|horas?|hours?|hrs?|h|d[ií]as?|days?|d|semanas?|weeks?)"
        let pattern = "\\b(?:in|en|dentro de)\\s+\(number)\\s*\(unit)(?:\\s*(?:y|and)?\\s*(media|(\\d{1,2})\\s*(?:minutos?|minutes?|mins?|m)?))?\\b"
        guard let groups = take(pattern, from: &phrase) else { return nil }

        let amount = groups[1].lowercased(), kind = groups[2].lowercased().folding(options: .diacriticInsensitive, locale: nil)
        let count = Int(amount) ?? 1, isHalf = ["half an", "media"].contains(amount)
        var wait = DateComponents()
        switch kind.first {
        case "m": wait.minute = count
        case "h": (wait.hour, wait.minute) = isHalf ? (0, 30) : (count, groups[3].lowercased() == "media" ? 30 : Int(groups[4]) ?? 0)
        case "d": wait.day = count
        default: wait.day = count * 7
        }
        return wait
    }

    // MARK: Fecha y hora

    private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue)

    private static func findDate(in phrase: String, calendar: Calendar) -> (Date, String)? {
        // Lo que macOS no reconoce, escrito como sí lo hace.
        var phrase = phrase
        replace("\\b(?:at noon|noon|al? mediod[ií]a|mediod[ií]a)\\b", with: "12:00 pm", in: &phrase)
        replace("\\b(?:a )?medianoche\\b", with: "12:00 am", in: &phrase)
        replace("\\b(at|a las?|@)\\s*(\\d{1,2})(?![\\d:.,/])(?!\\s*(?:[ap]\\.?\\s?m\\b|de la|del|de |hrs?\\b|h\\b))", with: "$1 $2:00", in: &phrase)
        replace("\\b(\\d{1,2})[:.](\\d{2})\\s*(?:hrs?|h)\\b", with: "$1:$2", in: &phrase)
        replace("\\b(\\d{1,2})\\s*(?:hrs?|h)\\b", with: "$1:00", in: &phrase)

        let matches = matches(in: phrase)
        guard let first = matches.first?.date else { return nil }
        let parts = matches.compactMap { Range($0.range, in: phrase).map { String(phrase[$0]) } }
        // "Mañana llamar a las 9" son dos trozos: juntos dicen una sola fecha.
        let joined = parts.count > 1 ? Self.matches(in: parts.joined(separator: " ")).first?.date : nil
        var rest = phrase
        for match in matches.reversed() {
            if let range = Range(match.range, in: rest) { rest.replaceSubrange(range, with: " ") }
        }
        return (joined ?? first, rest)
    }

    private static func matches(in phrase: String) -> [NSTextCheckingResult] {
        detector?.matches(in: phrase, range: NSRange(phrase.startIndex..., in: phrase)).filter { $0.date != nil } ?? []
    }

    /// Un recordatorio siempre es para más tarde: las nueve de hoy, si ya han pasado, son las de mañana.
    private static func upcoming(_ date: Date, after now: Date, calendar: Calendar) -> Date? {
        guard date <= now else { return date }
        let isRecent = now.timeIntervalSince(date) < 86_400
        return calendar.date(byAdding: isRecent ? .day : .year, value: 1, to: date).flatMap { $0 > now ? $0 : nil }
    }

    // MARK: Texto

    /// Sin las palabras que solo servían para la hora, y con mayúscula al principio.
    private static func trimmed(_ phrase: String) -> String {
        var text = phrase
        replace("^\\s*(?:remind me (?:to|of|that|about)|recu[eé]rdame(?: que)?|acu[eé]rdame de|recordarme|recordar)\\b", with: " ", in: &text)
        replace("\\s+", with: " ", in: &text)
        // Pueden quedar varias seguidas: "el lunes a las 9" deja "el" y "a las".
        let link = "(?:at|on|by|@|a las?|al|para (?:el|la|las|los)|para|el|la|las|los|de|del|del?|en|este|esta|this)"
        for _ in 0..<4 { replace("(?:^|\\s)\(link)\\s*$", with: "", in: &text) }
        replace("^\\s*(?:at|on|by|@|a las?|para el|el|on the|this|este|esta)\\s+(?=\\S)", with: "", in: &text)
        text = text.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ",;:.-")))
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    // MARK: Buscar y quitar

    /// Quita la primera coincidencia y devuelve sus grupos, con el texto entero en el 0.
    private static func take(_ pattern: String, from phrase: inout String) -> [String]? {
        guard let expression = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = expression.firstMatch(in: phrase, range: NSRange(phrase.startIndex..., in: phrase)),
              let range = Range(match.range, in: phrase)
        else { return nil }
        let groups = (0..<match.numberOfRanges).map { Range(match.range(at: $0), in: phrase).map { String(phrase[$0]) } ?? "" }
        phrase.replaceSubrange(range, with: " ")
        return groups
    }

    private static func replace(_ pattern: String, with template: String, in phrase: inout String) {
        phrase = phrase.replacingOccurrences(of: pattern, with: template, options: [.regularExpression, .caseInsensitive])
    }
}
