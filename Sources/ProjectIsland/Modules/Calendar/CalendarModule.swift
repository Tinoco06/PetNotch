import Foundation
import Observation
import SwiftUI

/// El mes y la hora en otras ciudades. No lee las citas: exigiría un permiso.
final class CalendarModule: IslandModule {
    static let descriptor = ModuleDescriptor(id: "calendar", name: String(localized: "Calendar"), page: .calendar, rows: 3)
    private static let key = "calendar.cities"

    let model = CalendarModel()
    private let context: ModuleContext

    init(context: ModuleContext) {
        self.context = context
    }

    func start() {
        model.clocks = (context.storage.value([String].self, for: Self.key) ?? []).compactMap(WorldClock.init)
        model.save = { [context] in context.storage.save($0.map(\.id), for: Self.key) }
    }

    func stop() {}

    var panel: AnyView? { AnyView(CalendarPanel(model: model)) }
    var options: AnyView? { AnyView(CalendarOptions(model: model)) }
}

@Observable
final class CalendarModel {
    var clocks: [WorldClock] = []
    @ObservationIgnored var save: ([WorldClock]) -> Void = { _ in }

    func add(_ id: String) {
        guard clocks.count < WorldClock.limit, let clock = WorldClock(id), !clocks.contains(clock) else { return }
        clocks.append(clock)
        save(clocks)
    }

    func remove(_ id: String) {
        clocks.removeAll { $0.id == id }
        save(clocks)
    }
}
