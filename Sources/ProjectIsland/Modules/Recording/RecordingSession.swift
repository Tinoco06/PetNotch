import Foundation

/// En qué punto está la grabación. No usa relojes ni habla con macOS: recibe lo que pasa y cuándo.
struct RecordingSession: Equatable {
    typealias Instant = ContinuousClock.Instant

    enum State: Equatable {
        case idle
        case recording(since: Instant)
        /// Ya no graba, pero macOS aún está cerrando el vídeo.
        case saving
    }

    private(set) var state = State.idle
    /// El último vídeo que ha salido bien.
    private(set) var last: Recording?
    /// El último intento no ha salido bien.
    private(set) var hasFailed = false

    mutating func hear(_ event: ScreenRecorder.Event, at now: Instant) {
        switch event {
        case .started: (state, hasFailed) = (.recording(since: now), false)
        case .stopped: state = .saving
        case .saved(let recording): (state, last) = (.idle, recording)
        case .failed: (state, hasFailed) = (.idle, true)
        }
    }
}

/// Lo que se oye en el vídeo.
struct RecordingSound: Codable, Equatable {
    /// Lo que suene en el Mac.
    var mac = true
    /// Lo que diga el usuario. Necesita el permiso del micrófono.
    var voice = false
}

/// Un vídeo ya guardado.
struct Recording: Equatable {
    let file: URL
    let length: Duration

    /// "0:42" o "1:05:00".
    var lengthText: String { ClockFormat(counts: .up, isPrecise: true).text(length / Duration.seconds(1)) }
}
