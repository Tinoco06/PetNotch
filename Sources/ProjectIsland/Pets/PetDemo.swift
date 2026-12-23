#if DEBUG || MEASURE
import PetCore

/// Para ver o medir un estado sin esperar a que salga: `scripts/run.sh debug -PetState walk`
enum PetDemo {
    /// Una personalidad con una sola obsesión. Entre medias descansa, porque nada sale tres
    /// veces seguidas.
    static func settings(for state: PetState) -> (PetPersonality, PetStateMachine.Timing) {
        var personality = PetPersonality(idle: 0, walk: 0, play: 0, sleep: 0)
        var timing = PetStateMachine.Timing()
        timing.sleepAfter = .seconds(86_400)
        if state != .idle { timing.idle = 0.2...0.4 }
        timing.home = 1...2
        switch state {
        case .walk: personality.walk = 1
        case .play: personality.play = 1
        case .sleep: personality.sleep = 1; timing.sleepAfter = .zero
        default: personality.idle = 1
        }
        return (personality, timing)
    }
}
#endif
