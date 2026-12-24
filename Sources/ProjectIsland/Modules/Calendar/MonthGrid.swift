import Foundation

/// Un mes en seis semanas, con los días de los meses vecinos que las completan. Siempre seis: así el
/// panel no cambia de tamaño al pasar de mes.
struct MonthGrid: Equatable {
    struct Day: Equatable, Identifiable {
        let id: Date
        let number: Int
        let isInMonth: Bool
        let isWeekend: Bool
    }

    let title: String
    /// Una letra por día, empezando por el que diga macOS.
    let weekdays: [String]
    let days: [Day]

    init(containing date: Date, calendar: Calendar) {
        let first = calendar.dateInterval(of: .month, for: date)?.start ?? date
        let month = calendar.component(.month, from: first)
        let lead = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        days = (0..<42).compactMap { calendar.date(byAdding: .day, value: $0 - lead, to: first) }.map { day in
            Day(
                id: day, number: calendar.component(.day, from: day),
                isInMonth: calendar.component(.month, from: day) == month, isWeekend: calendar.isDateInWeekend(day)
            )
        }
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        weekdays = (0..<symbols.count).map { symbols[($0 + calendar.firstWeekday - 1) % symbols.count] }

        var style = Date.FormatStyle(locale: calendar.locale ?? .current, calendar: calendar, timeZone: calendar.timeZone)
        style = style.month(.wide).year()
        // En español los meses van en minúscula, también al empezar.
        let name = first.formatted(style)
        title = name.prefix(1).uppercased() + name.dropFirst()
    }
}

/// La hora en otra ciudad.
struct WorldClock: Equatable, Identifiable {
    /// Las que caben en la tarjeta.
    static let limit = 3

    let zone: TimeZone
    var id: String { zone.identifier }

    init?(_ identifier: String) {
        guard let zone = TimeZone(identifier: identifier) else { return nil }
        self.zone = zone
    }

    /// "Tokio" o "Tokyo", según el idioma. El nombre lo sabe macOS.
    func city(in locale: Locale = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = zone
        formatter.dateFormat = "VVV"
        return formatter.string(from: .now)
    }

    func time(at date: Date, locale: Locale = .current) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)
        style.timeZone = zone
        return date.formatted(style)
    }

    /// "+8 h", "−3 h 30 min" o "same time", y si allí es otro día.
    func difference(at date: Date, from home: TimeZone = .current) -> String {
        let minutes = (zone.secondsFromGMT(for: date) - home.secondsFromGMT(for: date)) / 60
        var here = Calendar(identifier: .gregorian), there = here
        (here.timeZone, there.timeZone) = (home, zone)
        let days = here.component(.day, from: date) == there.component(.day, from: date)
        let hours = abs(minutes) / 60, rest = abs(minutes) % 60
        guard minutes != 0 else { return String(localized: "Same time") }
        let gap = "\(minutes > 0 ? "+" : "−")\(hours) h\(rest == 0 ? "" : " \(rest) min")"
        guard !days else { return gap }
        return minutes > 0 ? String(localized: "\(gap), tomorrow") : String(localized: "\(gap), yesterday")
    }

    /// Todas las que conoce macOS, por continentes y en orden alfabético. Son más de 400: se preparan
    /// una vez, al abrir Ajustes.
    static let regions = regions(locale: .current)

    static func regions(locale: Locale) -> [(name: String, clocks: [(id: String, city: String)])] {
        let names: [(id: String, name: String)] = [
            (id: "America", String(localized: "Americas")), (id: "Europe", String(localized: "Europe")),
            (id: "Asia", String(localized: "Asia")), (id: "Africa", String(localized: "Africa")),
            (id: "Australia", String(localized: "Australia")), (id: "Pacific", String(localized: "Pacific")),
            (id: "Atlantic", String(localized: "Atlantic")), (id: "Indian", String(localized: "Indian Ocean")),
        ]
        let all = Dictionary(grouping: TimeZone.knownTimeZoneIdentifiers) { String($0.prefix { $0 != "/" }) }
        return names.compactMap { id, name in
            guard let ids = all[id] else { return nil }
            let clocks = ids.compactMap(WorldClock.init).map { (id: $0.id, city: $0.city(in: locale)) }
            return (name, clocks.sorted { $0.city.localizedStandardCompare($1.city) == .orderedAscending })
        }
    }
}
