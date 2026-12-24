import Foundation
@testable import ProjectIsland
import Testing

@Suite("Calendario")
struct CalendarTests {
    private func calendar(_ locale: String, firstWeekday: Int? = nil) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: locale)
        calendar.timeZone = TimeZone(identifier: "Europe/Madrid")!
        if let firstWeekday { calendar.firstWeekday = firstWeekday }
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12, in calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    @Test("Empieza la semana en el día que diga macOS", arguments: [1, 2, 7])
    func firstWeekday(first: Int) {
        let calendar = calendar("en_US", firstWeekday: first)
        let grid = MonthGrid(containing: date(2026, 12, 24, in: calendar), calendar: calendar)
        #expect(grid.title == "December 2026")
        #expect(calendar.component(.weekday, from: grid.days[0].id) == first)
        #expect(grid.weekdays.count == 7 && grid.weekdays[0] == calendar.veryShortStandaloneWeekdaySymbols[first - 1])
        #expect(grid.days.filter(\.isInMonth).map(\.number) == Array(1...31))
    }

    @Test("Siempre seis semanas seguidas, en cualquier mes y también cuando cambia la hora", arguments: 0..<36)
    func anyMonth(offset: Int) throws {
        let calendar = calendar("es_ES", firstWeekday: 2)
        let month = try #require(calendar.date(byAdding: .month, value: offset, to: date(2026, 1, 15, in: calendar)))
        let grid = MonthGrid(containing: month, calendar: calendar)
        #expect(grid.days.count == 42 && Set(grid.days.map(\.id)).count == 42)
        for (day, next) in zip(grid.days, grid.days.dropFirst()) {
            #expect(calendar.dateComponents([.day], from: day.id, to: next.id).day == 1)
            #expect(calendar.component(.hour, from: day.id) == 0)
        }
        #expect(grid.days.filter(\.isInMonth).count == calendar.range(of: .day, in: .month, for: month)?.count)
        #expect(grid.days.firstIndex(where: \.isInMonth).map { $0 < 7 } == true)
        #expect(grid.title.first?.isUppercase == true)
    }

    @Test("La hora, la diferencia y si allí es otro día")
    func clocks() throws {
        let madrid = calendar("es_ES"), home = madrid.timeZone
        let night = date(2026, 12, 24, hour: 22, in: madrid)
        let locale = Locale(identifier: "es_ES")
        let expected = [
            ("Asia/Tokyo", "Tokio", "6:00", "+8 h, tomorrow"), ("America/Tegucigalpa", "Tegucigalpa", "15:00", "−7 h"),
            ("Asia/Kolkata", "Calcuta", "2:30", "+4 h 30 min, tomorrow"), ("Europe/Paris", "París", "22:00", "Same time"),
            ("America/Los_Angeles", "Los Ángeles", "13:00", "−9 h"),
        ]
        for (id, city, time, difference) in expected {
            let clock = try #require(WorldClock(id))
            #expect(clock.city(in: locale) == city)
            #expect(clock.time(at: night, locale: locale) == time)
            #expect(clock.difference(at: night, from: home) == difference)
        }
        #expect(WorldClock("Marte/Olimpo") == nil)
    }

    @Test("Se puede elegir cualquier ciudad que conozca macOS, sin repetirlas")
    func regions() {
        let regions = WorldClock.regions(locale: Locale(identifier: "es"))
        #expect(regions.count == 8)
        let ids = regions.flatMap { $0.clocks.map(\.id) }
        #expect(ids.count > 350 && Set(ids).count == ids.count)
        for region in regions {
            #expect(region.clocks.allSatisfy { !$0.city.isEmpty && !$0.city.contains("/") })
        }
    }

    @Test("Las ciudades se guardan, y no caben más de tres")
    func cities() {
        var files: [String: Data] = [:]
        func open() -> CalendarModule {
            let module = CalendarModule(context: ModuleContext(
                post: { _ in }, end: { _ in }, storage: ModuleStorage(load: { files[$0] }, save: { files[$0] = $1 })
            ))
            module.start()
            return module
        }
        let first = open()
        for id in ["Asia/Tokyo", "Asia/Tokyo", "Nada", "Europe/Madrid", "America/Lima", "Africa/Cairo"] { first.model.add(id) }
        #expect(first.model.clocks.map(\.id) == ["Asia/Tokyo", "Europe/Madrid", "America/Lima"])
        first.model.remove("Europe/Madrid")
        #expect(open().model.clocks.map(\.id) == ["Asia/Tokyo", "America/Lima"])
    }
}
