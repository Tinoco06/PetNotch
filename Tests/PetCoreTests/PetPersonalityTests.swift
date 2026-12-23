@testable import PetCore
import Testing

@Suite("Personalidad")
struct PetPersonalityTests {
    private func draws(_ activity: PetActivity, canMove: Bool = true, count: Int = 20_000) -> [PetState] {
        var random = SeededGenerator(seed: 5)
        var history: [PetState] = []
        for _ in 0..<count {
            history.append(PetPersonality.standard.next(
                after: Array(history.suffix(2)), activity: activity, canMove: canMove, using: &random
            ))
        }
        return history
    }

    private func share(_ state: PetState, in draws: [PetState]) -> Double {
        Double(draws.count { $0 == state }) / Double(draws.count)
    }

    @Test("El primer sorteo respeta los pesos de Milo")
    func weights() {
        var random = SeededGenerator(seed: 1)
        let first = (0..<40_000).map { _ in
            PetPersonality.standard.next(after: [], activity: .normal, canMove: true, using: &random)
        }
        #expect(abs(share(.idle, in: first) - 0.35) < 0.01)
        #expect(abs(share(.walk, in: first) - 0.25) < 0.01)
        #expect(abs(share(.play, in: first) - 0.10) < 0.01)
        #expect(abs(share(.sleep, in: first) - 0.30) < 0.01)
    }

    @Test("Nada sale tres veces seguidas", arguments: PetActivity.allCases)
    func noTriples(activity: PetActivity) {
        let draws = draws(activity)
        for i in 2..<draws.count { #expect(!(draws[i] == draws[i - 1] && draws[i] == draws[i - 2])) }
    }

    @Test("Cuanta más actividad, más pasea y juega")
    func activity() {
        let moving = PetActivity.allCases.map { activity in
            share(.walk, in: draws(activity)) + share(.play, in: draws(activity))
        }
        #expect(moving[0] < moving[1])
        #expect(moving[1] < moving[2])
    }

    @Test("Sin poder moverse, ni pasea ni juega")
    func still() {
        #expect(Set(draws(.active, canMove: false)) == [.idle, .sleep])
    }

    @Test("Con todos los pesos a cero, se queda quieta")
    func noWeights() {
        var random = SeededGenerator(seed: 1)
        let nothing = PetPersonality(idle: 0, walk: 0, play: 0, sleep: 0)
        #expect(nothing.next(after: [], activity: .normal, canMove: true, using: &random) == .idle)
    }
}
