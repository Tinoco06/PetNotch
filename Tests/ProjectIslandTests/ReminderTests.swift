import AppKit
import Foundation
@testable import ProjectIsland
import Testing

/// Jueves 24 de diciembre de 2026, a las 11:04.
private let calendar = Calendar.wall
private let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 11, minute: 4))!
private func date(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0, year: Int = 2026) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

@Suite("Frases de los recordatorios")
struct ReminderPhraseTests {
    @Test("Dentro de un rato", arguments: [
        ("call mom in 20 minutes", "Call mom", 20), ("in 20 min tea", "Tea", 20), ("llamar a mamá en 20 minutos", "Llamar a mamá", 20),
        ("en 5 min sacar la pizza", "Sacar la pizza", 5), ("pizza in half an hour", "Pizza", 30), ("en media hora salir", "Salir", 30),
        ("dentro de una hora reunión", "Reunión", 60), ("in an hour stretch", "Stretch", 60), ("en 1 hora y 30 minutos salir", "Salir", 90),
        ("salir en 2 horas y media", "Salir", 150), ("in 1h 15m call", "Call", 75), ("en 3 días pagar", "Pagar", 4320), ("review in 2 weeks", "Review", 20160),
        ("sacar la ropa en 45", "Sacar la ropa", 45), ("stand up in 5", "Stand up", 5),
    ])
    func wait(phrase: String, text: String, minutes: Int) {
        let found = ReminderPhrase(phrase, now: now)
        #expect(found.text == text)
        #expect(found.date == calendar.date(byAdding: .minute, value: minutes, to: now), "\(phrase)")
        #expect(found.repetition == .once)
    }

    /// macOS cuenta desde la hora de verdad, así que aquí solo se comprueba la hora del día.
    @Test("A una hora", arguments: [
        ("Call the dentist at 10:42", "Call the dentist", [10, 22], 42), ("Llamar al dentista a las 10:42", "Llamar al dentista", [10, 22], 42),
        ("meeting 3pm", "Meeting", [15], 0), ("reunión 15:30", "Reunión", [15], 30), ("reunión a las 15h", "Reunión", [15], 0),
        ("sacar la basura a las 8 de la noche", "Sacar la basura", [20], 0), ("take pill at 8", "Take pill", [8, 20], 0),
        ("at 8 take pill", "Take pill", [8, 20], 0), ("noon lunch", "Lunch", [12], 0), ("comer al mediodía", "Comer", [12], 0), ("a medianoche brindar", "Brindar", [0], 0),
        ("recuérdame llamar a las 17:00", "Llamar", [17], 0), ("remind me to call Ana at 5pm", "Call Ana", [17], 0),
    ])
    func time(phrase: String, text: String, hours: [Int], minute: Int) throws {
        let current = Date.now
        let found = ReminderPhrase(phrase, now: current)
        #expect(found.text == text)
        let date = try #require(found.date, "\(phrase)")
        #expect(hours.contains(calendar.component(.hour, from: date)), "\(phrase): \(date)")
        #expect(calendar.component(.minute, from: date) == minute)
        #expect(date > current && date.timeIntervalSince(current) <= 86_400)
    }

    @Test("Otro día", arguments: [
        ("water plants tomorrow at 9", "Water plants", 1, 9), ("regar las plantas mañana a las 9", "Regar las plantas", 1, 9),
        ("mañana llamar a las 9", "Llamar", 1, 9), ("pasado mañana a las 10 dentista", "Dentista", 2, 10), ("comprar pan mañana", "Comprar pan", 1, 12),
    ])
    func otherDay(phrase: String, text: String, days: Int, hour: Int) throws {
        let current = Date.now
        let found = ReminderPhrase(phrase, now: current)
        #expect(found.text == text)
        let date = try #require(found.date, "\(phrase)")
        let expected = try #require(calendar.date(byAdding: .day, value: days, to: current))
        #expect(calendar.isDate(date, inSameDayAs: expected) && calendar.component(.hour, from: date) == hour, "\(phrase): \(date)")
    }

    @Test("Un día de la semana", arguments: [
        ("pagar el lunes a las 5 de la tarde", "Pagar", 2, 17, Reminder.Repetition.once), ("monday standup 9:15 am", "Standup", 2, 9, .once),
        ("water plants every monday at 8am", "Water plants", 2, 8, .weekly), ("cada martes a las 7 de la tarde clase de piano", "Clase de piano", 3, 19, .weekly),
        ("todos los viernes a las 18:00 cervezas", "Cervezas", 6, 18, .weekly),
    ])
    func weekday(phrase: String, text: String, weekday: Int, hour: Int, repetition: Reminder.Repetition) throws {
        let found = ReminderPhrase(phrase, now: .now)
        #expect(found.text == text && found.repetition == repetition)
        let date = try #require(found.date, "\(phrase)")
        #expect(calendar.component(.weekday, from: date) == weekday && calendar.component(.hour, from: date) == hour, "\(phrase): \(date)")
    }

    @Test("Repeticiones", arguments: [
        ("every day at 8am take pill", "Take pill", Reminder.Repetition.daily), ("tomar la pastilla cada día a las 8 de la mañana", "Tomar la pastilla", .daily),
        ("todos los días a las 9 am correo", "Correo", .daily), ("standup every weekday at 9:30 am", "Standup", .weekdays),
        ("entre semana a las 7 am despertar", "Despertar", .weekdays), ("weekly report friday 4pm", "Report", .weekly),
    ])
    func repetition(phrase: String, text: String, repetition: Reminder.Repetition) {
        let found = ReminderPhrase(phrase, now: .now)
        #expect(found.text == text && found.repetition == repetition && found.date != nil, "\(phrase): \(found)")
    }

    @Test("Sin hora, no la inventa, y los números de otra cosa no lo son", arguments: [
        "buy 2 apples", "Comprar 3 manzanas", "Llamar a Ana", "piso 3", "",
    ])
    func noDate(phrase: String) {
        let found = ReminderPhrase(phrase, now: now)
        #expect(found.date == nil && found.repetition == .once)
        #expect(found.text.lowercased() == phrase.lowercased())
    }

    @Test("Solo la hora, sin decir qué", arguments: ["in 10 minutes", "mañana a las 9", "tomorrow at 9"])
    func onlyTime(phrase: String) {
        let found = ReminderPhrase(phrase, now: .now)
        #expect(found.text.isEmpty && found.date != nil)
    }
}

@Suite("Recordatorios")
struct ReminderListTests {
    private func reminder(_ text: String, _ date: Date, _ repetition: Reminder.Repetition = .once) -> Reminder {
        Reminder(text: text, date: date, repetition: repetition)
    }

    @Test("Salen por orden, y los de una vez no vuelven")
    func order() {
        var list = ReminderList()
        list.add(reminder("b", date(12, 24, 13)))
        list.add(reminder("a", date(12, 24, 12)))
        #expect(list.upcoming.map(\.text) == ["a", "b"])
        #expect(list.takeDue(at: now).isEmpty)
        #expect(list.takeDue(at: date(12, 24, 12)).map(\.text) == ["a"])
        #expect(list.rung.map(\.text) == ["a"] && list.upcoming.map(\.text) == ["b"])
        // Con el Mac apagado dos días, sale al volver.
        #expect(list.takeDue(at: date(12, 26, 9)).map(\.text) == ["b"])
        #expect(list.rung.map(\.text) == ["b", "a"] && list.upcoming.isEmpty)
    }

    @Test("Los que se repiten vuelven a su hora, sin acumular los días perdidos")
    func repeating() throws {
        var list = ReminderList()
        list.add(reminder("diario", date(12, 24, 9), .daily))
        #expect(list.takeDue(at: date(12, 27, 10)).count == 1)
        #expect(list.upcoming.map { $0.date() } == [date(12, 28, 9)])
        #expect(list.takeDue(at: date(12, 28, 9)).count == 1)
        #expect(list.rung.count == 1)
    }

    @Test("Entre semana salta el fin de semana, y cada semana conserva el día")
    func weekly() throws {
        // El 25 de diciembre de 2026 es viernes.
        let work = reminder("trabajo", date(12, 25, 9), .weekdays)
        #expect(work.following(date(12, 25, 9))?.date() == date(12, 28, 9))
        #expect(reminder("sábado", date(12, 26, 9), .weekdays).date() == date(12, 28, 9))
        let weekly = reminder("semanal", date(12, 25, 9), .weekly)
        #expect(weekly.following(date(12, 25, 9))?.date() == date(1, 1, 9, year: 2027))
        #expect(weekly.following(date(1, 4, 9, year: 2027))?.date() == date(1, 8, 9, year: 2027))
        #expect(reminder("una vez", date(12, 25, 9)).following(date(12, 25, 9)) == nil)
    }

    @Test("Guarda la hora de la pared: en otro país suena a la misma hora de allí")
    func travelling() throws {
        var madrid = Calendar.wall, tokyo = Calendar.wall
        madrid.timeZone = try #require(TimeZone(identifier: "Europe/Madrid"))
        tokyo.timeZone = try #require(TimeZone(identifier: "Asia/Tokyo"))
        let nine = try #require(madrid.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 9)))
        let reminder = Reminder(text: "x", date: nine, calendar: madrid)
        #expect(tokyo.component(.hour, from: reminder.date(in: tokyo)) == 9)
        #expect(reminder.date(in: madrid).timeIntervalSince(reminder.date(in: tokyo)) == 8 * 3600)
    }

    @Test("El día que se adelanta el reloj, el de las 2:30 suena a las 3 y al siguiente vuelve a su hora")
    func daylightSaving() throws {
        var madrid = Calendar.wall
        madrid.timeZone = try #require(TimeZone(identifier: "Europe/Madrid"))
        func at(_ day: Int, _ hour: Int, _ minute: Int) throws -> Date {
            try #require(madrid.date(from: DateComponents(year: 2027, month: 3, day: day, hour: hour, minute: minute)))
        }
        // En 2027 se adelanta el domingo 28 de marzo.
        let first = Reminder(text: "x", date: try at(27, 2, 30), repetition: .daily, calendar: madrid)
        let second = try #require(first.following(try at(27, 2, 30), calendar: madrid))
        let before = try at(28, 1, 59), after = try at(28, 3, 30)
        #expect(second.date(in: madrid) > before && second.date(in: madrid) <= after)
        let third = try #require(second.following(second.date(in: madrid), calendar: madrid))
        let usual = try at(29, 2, 30)
        #expect(third.date(in: madrid) == usual)
    }

    @Test("Posponer lo devuelve a la lista, y el que se repite conserva su próxima vez")
    func snooze() throws {
        var list = ReminderList()
        list.add(reminder("diario", date(12, 24, 9), .daily))
        let due = try #require(list.takeDue(at: now).first)
        list.snooze(due.id, until: date(12, 24, 11, 14))
        #expect(list.rung.isEmpty)
        #expect(list.upcoming.map { $0.date() } == [date(12, 24, 11, 14), date(12, 25, 9)])
        #expect(list.upcoming.map(\.repetition) == [.once, .daily])
    }

    @Test("Hay un máximo, los vacíos no valen y los largos se recortan")
    func limits() {
        var list = ReminderList()
        list.add(reminder("  ", now))
        #expect(list.upcoming.isEmpty)
        for i in 0..<60 { list.add(reminder("\(i)", date(12, 25, 9))) }
        #expect(list.upcoming.count == ReminderList.capacity && list.isFull)
        #expect(reminder(String(repeating: "a", count: 500), now).text.count == Reminder.longest)
    }

    @Test("Se guardan y se recuperan iguales")
    func coding() throws {
        var list = ReminderList()
        list.add(reminder("uno", date(12, 25, 9), .weekly))
        list.add(reminder("dos", date(12, 24, 9)))
        _ = list.takeDue(at: now)
        let copy = try JSONDecoder().decode(ReminderList.self, from: JSONEncoder().encode(list))
        #expect(copy == list)
    }
}

@Suite("Módulo de recordatorios")
final class RemindersModuleTests {
    private var log: [String] = [], files: [String: Data] = [:]
    private var lost: (() -> Void)?

    private func makeModule(at time: Date = now) -> RemindersModule {
        let module = RemindersModule(context: ModuleContext(
            post: { [unowned self] in log.append("post \($0.id)") }, end: { [unowned self] in log.append("end \($0)") },
            tellPet: { [unowned self] in log.append("\($0)") },
            keyboard: KeyboardAccess(
                take: { [unowned self] in log.append("teclado"); lost = $0 }, giveBack: { [unowned self] in log.append("devuelto") }
            ),
            storage: ModuleStorage(load: { [unowned self] in files[$0] }, save: { [unowned self] in files[$0] = $1 })
        ))
        module.chime = { [unowned self] in log.append("chime") }
        module.clock = { time }
        module.start()
        log = []
        return module
    }

    @Test("Escribirlo pide el teclado, y guardarlo lo devuelve")
    func writing() {
        let module = makeModule()
        module.model.edit(true)
        #expect(log == ["teclado"] && module.model.isEditing)
        module.model.draft = "Regar las plantas"
        #expect(!module.model.submit() && module.model.isEditing)
        module.model.draft = "Regar las plantas en 20 min"
        log = []
        #expect(module.model.submit(now: now))
        #expect(!module.model.isEditing && module.model.draft.isEmpty)
        #expect(module.model.list.upcoming.map(\.text) == ["Regar las plantas"])
        #expect(module.model.list.upcoming.first?.date() == date(12, 24, 11, 24))
        #expect(log.last == "devuelto" && !files.isEmpty)
    }

    @Test("Si te vas a otra ventana, lo escrito espera a que vuelvas")
    func interrupted() {
        let module = makeModule()
        module.model.edit(true)
        module.model.draft = "Llamar a"
        lost?()
        #expect(!module.model.isEditing && module.model.draft == "Llamar a")
    }

    @Test("Suena una vez, aunque la app estuviera cerrada a su hora, y se queda hasta darlo por hecho")
    func survivesRestart() throws {
        let first = makeModule()
        first.model.change { $0.add(Reminder(text: "Dentista", date: date(12, 24, 12))) }
        #expect(!log.contains("chime"))
        first.stop()

        let second = RemindersModuleTests.reopened(self, at: date(12, 24, 15))
        #expect(log == ["post reminders.due", "chime", "startle"])
        #expect(second.model.list.rung.map(\.text) == ["Dentista"] && second.model.list.upcoming.isEmpty)

        log = []
        let id = try #require(second.model.list.rung.first?.id)
        second.model.change { $0.snooze(id, until: date(12, 24, 15, 10)) }
        #expect(log == ["end reminders.due"] && second.model.list.upcoming.count == 1)
        // Volver a abrirla no lo hace sonar otra vez.
        log = []
        _ = RemindersModuleTests.reopened(self, at: date(12, 24, 15, 1))
        #expect(!log.contains("chime"))
    }

    /// Como cerrar la app y abrirla más tarde, sin borrar lo que publica al arrancar.
    private static func reopened(_ test: RemindersModuleTests, at time: Date) -> RemindersModule {
        test.log = []
        let module = RemindersModule(context: ModuleContext(
            post: { test.log.append("post \($0.id)") }, end: { test.log.append("end \($0)") }, tellPet: { test.log.append("\($0)") },
            storage: ModuleStorage(load: { test.files[$0] }, save: { test.files[$0] = $1 })
        ))
        module.chime = { test.log.append("chime") }
        module.clock = { time }
        module.start()
        return module
    }

    @Test("Con la app abierta, suena a su hora")
    func onTime() async throws {
        let module = makeModule()
        module.clock = { .now }
        // La hora se guarda en minutos: la de este ya ha empezado.
        module.model.change { $0.add(Reminder(text: "ya", date: .now)) }
        try await eventually { self.log.contains("chime") }
        module.model.change { $0.add(Reminder(text: "luego", date: .now + 3600)) }
        log = []
        try await Task.sleep(for: .milliseconds(100))
        #expect(!log.contains("chime"))
        module.stop()
    }
}

/// La tarjeta dentro de la isla de verdad, en una pantalla inventada y sin quitarle el teclado a nadie.
@Suite("Escribir en el notch")
final class ReminderTypingTests {
    private var isTaken = false
    private lazy var island = IslandController(sight: { _ in .clear }, keyboard: Keyboard(
        take: { [unowned self] in $0.acceptsKeyboard = true; isTaken = true },
        giveBack: { [unowned self] in $0.acceptsKeyboard = false; isTaken = false }
    ))
    private lazy var modules = ModuleRegistry(
        modules: [RemindersModule.self], settings: SettingsStore(defaults: MemoryDefaults()),
        context: ModuleContext(
            post: { [island] in island.post($0) }, end: { [island] in island.end($0) },
            keyboard: KeyboardAccess(take: { [island] in island.takeKeyboard(lost: $0) }, giveBack: { [island] in island.giveBackKeyboard() })
        ),
        endAll: { [island] in island.endAll(module: $0) }
    )

    private func type(_ text: String, code: UInt16 = 0, in window: NSWindow) throws {
        for character in text {
            window.sendEvent(try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, characters: String(character),
                charactersIgnoringModifiers: String(character), isARepeat: false, keyCode: code
            )))
        }
    }

    @Test("Se pulsa, se escribe y con Intro queda guardado. Mientras tanto, irse con el cursor no la cierra")
    func typing() async throws {
        island.modules = modules
        island.followsPointer = false
        island.update(try farAway(), isDisplayAwake: true)
        modules.startEnabled()
        defer { modules.stopAll(); island.update(nil, isDisplayAwake: true) }
        let module = try #require(modules.module(RemindersModule.self)), panel = island.panel
        island.send(.click)
        // Hasta que termina de abrirse, la tarjeta no está en su sitio.
        try await eventually {
            panel.contentView?.layoutSubtreeIfNeeded()
            try? press(CGPoint(x: 260, y: 62), in: panel)
            return module.model.isEditing
        }
        #expect(isTaken && panel.canBecomeKey)
        island.send(.pointer(inside: false))
        try await Task.sleep(for: .milliseconds(500))
        #expect(island.model.phase == .expanded)

        try await eventually { panel.firstResponder is NSTextView }
        try type("Pan en 10 min", in: panel)
        try await eventually { module.model.draft == "Pan en 10 min" }
        try type("\r", code: 36, in: panel)
        try await eventually { !module.model.isEditing }
        #expect(module.model.list.upcoming.map(\.text) == ["Pan"])
        #expect(!isTaken && !panel.canBecomeKey)
        // Ya no escribe y el cursor está fuera: ahora sí se cierra.
        try await eventually { island.model.phase == .idle }
    }

    @Test("Cerrar la isla devuelve el teclado y no pierde lo escrito")
    func closing() throws {
        island.modules = modules
        island.followsPointer = false
        island.update(try farAway(), isDisplayAwake: true)
        modules.startEnabled()
        defer { modules.stopAll(); island.update(nil, isDisplayAwake: true) }
        let module = try #require(modules.module(RemindersModule.self))
        // Cerrada no se lo puede quedar nadie.
        module.model.edit(true)
        #expect(!isTaken && !module.model.isEditing)

        island.send(.click)
        module.model.edit(true)
        module.model.draft = "a medias"
        #expect(isTaken)
        island.panel.onEscape()
        #expect(!isTaken && !module.model.isEditing && module.model.draft == "a medias" && island.model.phase == .idle)

        // Irse a otra página también lo suelta.
        island.send(.click)
        module.model.edit(true)
        #expect(isTaken)
        island.model.onPage(.now)
        #expect(!isTaken && !module.model.isEditing && island.model.phase == .expanded)
    }
}
