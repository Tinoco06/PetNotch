import PetCore

/// Traduce lo que decide la máquina de estados a dibujo: qué clip, a qué ritmo y hacia dónde.
final class PetAnimator {
    private let sprites: PetSprites
    private let renderer: PetRenderer
    private var shown: PetState?

    /// Con Reducir movimiento, poses fijas y fundidos.
    var isStill = false {
        didSet { if isStill != oldValue { shown = nil } }
    }

    init(sprites: PetSprites, renderer: PetRenderer) {
        self.sprites = sprites
        self.renderer = renderer
    }

    func show(_ action: PetAction) {
        guard let clip = clip(for: action.state) else {
            shown = nil
            return renderer.hide()
        }
        // Toda interrupción empieza donde se la ve, para que no dé un salto.
        renderer.stop()
        if let from = action.move?.from { renderer.move(to: from, duration: 0) }
        renderer.face(clip.mirrors ? action.facing : .right)
        // Girarse a mirar no reinicia la respiración. Un paseo sí: avanza a la vez que las patas.
        if action.state != shown || !clip.loops || action.move != nil {
            shown = action.state
            renderer.play(clip, rate: isStill ? 0 : rate(of: clip, for: action))
        }
        if let move = action.move {
            renderer.move(to: move.destination, duration: move.duration / Duration.seconds(1))
        }
    }

    /// Correr es andar deprisa, si no hay un dibujo mejor.
    private func clip(for state: PetState) -> PetSprites.Clip? {
        sprites.clips[state] ?? (state == .run ? sprites.clips[.walk] : nil)
    }

    /// El que hace que los pies no resbalen a la velocidad a la que va.
    private func rate(of clip: PetSprites.Clip, for action: PetAction) -> Double {
        guard let speed = clip.speed, let move = action.move, move.duration > .zero else { return 1 }
        return Double(abs(move.destination - renderer.x)) / (move.duration / Duration.seconds(1)) / speed
    }
}
