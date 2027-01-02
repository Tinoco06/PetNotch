import PetCore
import QuartzCore

/// Renderizador con Core Animation. Las animaciones las ejecuta macOS fuera de la app: aquí solo
/// se despierta al empezar cada una.
final class CALayerPetRenderer: PetRenderer {
    private enum Key { static let walk = "walk", frames = "frames", fade = "fade" }

    private let stage: PetStage
    private let root: CALayer
    /// El lienzo entero. Se mueve y se refleja; no dibuja nada.
    private let body = StillLayer()
    /// El dibujo recortado.
    private let sprite = StillLayer()
    /// De dónde salió el paseo en marcha.
    private var walkStart = 0
    /// Antes de este momento es imposible que ya haya llegado.
    private var walkMiddle: CFTimeInterval = 0
    /// Lo que avanza con cada fotograma del dibujo actual.
    private var stride = 1.0

    init(stage: PetStage, in root: CALayer) {
        self.stage = stage
        self.root = root
        body.bounds = CGRect(origin: .zero, size: CGSize(
            width: stage.canvas.width * stage.pixel, height: stage.canvas.height * stage.pixel
        ))
        body.anchorPoint = CGPoint(x: 0.5, y: 0)
        body.position = CGPoint(x: position(0), y: stage.origin.y)
        body.isHidden = true
        // Sin esto, los píxeles se ven borrosos al ampliarlos.
        sprite.magnificationFilter = .nearest
        sprite.minificationFilter = .nearest
        sprite.allowsEdgeAntialiasing = false
        body.addSublayer(sprite)
        root.addSublayer(body)
        if stage.geometry.isDrawn { root.addSublayer(Self.notch(on: stage)) }
    }

    var x: Int {
        guard body.animation(forKey: Key.walk) != nil else { return column(at: body.position.x) }
        // Hasta que macOS dibuja el paseo por primera vez, se la ve donde empezó. En ese momento
        // puede no responder nada, o responder con el destino si está muy ocupado.
        let shown = body.presentation().map { column(at: $0.position.x) } ?? walkStart
        let isTooSoon = shown == column(at: body.position.x) && CACurrentMediaTime() < walkMiddle
        return isTooSoon ? walkStart : shown
    }

    var spriteFrame: CGRect { root.convert(sprite.frame, from: body) }

    func play(_ clip: PetSprites.Clip, rate: Double) {
        if rate == 0, !body.isHidden { fade() }
        body.isHidden = false
        sprite.removeAnimation(forKey: Key.frames)
        stride = clip.stride
        sprite.contents = clip.image
        sprite.frame = clip.bounds.applying(CGAffineTransform(scaleX: stage.pixel, y: stage.pixel))
        // Lo que queda al terminar: el final si solo se ve una vez.
        sprite.contentsRect = (clip.loops || rate == 0 ? clip.steps.first : clip.steps.last) ?? .zero

        // Solo los pasos que cambian el dibujo: uno repetido hace trabajar a macOS igual que los demás.
        let steps = clip.steps
        let changes = steps.indices.filter { $0 == 0 || steps[$0] != steps[$0 - 1] }
        guard rate > 0, changes.count > 1 else { return }
        let frames = CAKeyframeAnimation(keyPath: #keyPath(CALayer.contentsRect))
        frames.values = changes.map { NSValue(rect: steps[$0]) }
        frames.keyTimes = changes.map { NSNumber(value: Double($0) / Double(steps.count)) } + [1]
        frames.duration = clip.duration / rate
        frames.repeatCount = clip.loops ? clip.laps.map { Float($0) } ?? .infinity : 1
        run(frames, stepsPerSecond: Double(changes.count) / frames.duration, on: sprite, key: Key.frames)
    }

    func face(_ facing: PetFacing) {
        body.transform = facing == .right ? CATransform3DIdentity : CATransform3DMakeScale(-1, 1, 1)
    }

    func move(to x: Int, duration: TimeInterval) {
        let start = self.x
        body.removeAnimation(forKey: Key.walk)
        if duration == 0, !body.isHidden { fade() }
        body.position.x = position(x)
        guard duration > 0, x != start else { return }

        walkStart = start
        walkMiddle = CACurrentMediaTime() + duration / 2
        let distance = Double(abs(x - start)), steps = Int((distance / stride).rounded(.up))
        let walk = CAKeyframeAnimation(keyPath: "position.x")
        // Avanza a la vez que cambia el fotograma: los pies no resbalan y macOS redibuja la mitad
        // de veces que de píxel en píxel. En píxeles enteros de arte, para no emborronarse.
        walk.values = (1...steps).map {
            let walked = Int(min(Double($0) * stride, distance).rounded())
            return position(x > start ? start + walked : start - walked)
        }
        // Si la distancia no es exacta, lo que se acorta es el último paso.
        walk.keyTimes = (0..<steps).map { NSNumber(value: Double($0) * stride / distance) } + [1]
        walk.duration = duration
        run(walk, stepsPerSecond: distance / stride / duration, on: body, key: Key.walk)
        #if DEBUG || MEASURE
        if DebugOptions.petSmooth {
            let smooth = CABasicAnimation(keyPath: "position.x")
            smooth.fromValue = position(start)
            smooth.duration = duration
            body.add(smooth, forKey: Key.walk)
        }
        #endif
    }

    func stop() {
        guard body.animation(forKey: Key.walk) != nil else { return }
        let shown = x
        body.removeAnimation(forKey: Key.walk)
        body.position.x = position(shown)
    }

    func hide() {
        stop()
        sprite.removeAnimation(forKey: Key.frames)
        body.isHidden = true
    }

    /// Lo que tapa a la mascota cuando no hay un notch de verdad. La isla dibuja el mismo encima, pero puede
    /// estar apagada.
    private static func notch(on stage: PetStage) -> CALayer {
        let metrics = DesignTokens.island(at: stage.geometry), notch = stage.geometry.notchFrame(in: stage.window)
        let size = CGSize(width: notch.width + 2 * metrics.idleTopRadius, height: notch.height)
        let shape = IslandShape(topRadius: metrics.idleTopRadius, bottomRadius: metrics.idleRadius)
        let layer = CAShapeLayer()
        layer.frame = CGRect(origin: CGPoint(x: notch.minX - metrics.idleTopRadius, y: stage.window.height - notch.maxY), size: size)
        // La forma mide desde arriba, y las capas, desde abajo.
        layer.path = shape.path(in: CGRect(origin: .zero, size: size))
            .applying(CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: size.height)).cgPath
        layer.contentsScale = stage.geometry.scale
        return layer
    }

    private func position(_ x: Int) -> CGFloat { stage.origin.x + CGFloat(x) * stage.pixel }
    private func column(at position: CGFloat) -> Int { Int(((position - stage.origin.x) / stage.pixel).rounded()) }

    /// Pasa de un valor al siguiente sin intermedios. El rango pide a las pantallas ProMotion que no
    /// suban los fps por esto; en una de 60 Hz no cambia nada.
    private func run(_ animation: CAKeyframeAnimation, stepsPerSecond: Double, on layer: CALayer, key: String) {
        animation.calculationMode = .discrete
        let rate = Float(stepsPerSecond)
        animation.preferredFrameRateRange = CAFrameRateRange(minimum: min(8, rate), maximum: max(30, rate), preferred: rate)
        layer.add(animation, forKey: key)
    }

    /// Para Reducir movimiento. Va en la capa de fuera porque también cambia la posición.
    private func fade() {
        let fade = CATransition()
        fade.type = .fade
        fade.duration = 0.2
        root.add(fade, forKey: Key.fade)
    }
}

/// Capa sin las animaciones que Core Animation añade por su cuenta a cada cambio.
private nonisolated final class StillLayer: CALayer {
    override func action(forKey event: String) -> (any CAAction)? { nil }
}
