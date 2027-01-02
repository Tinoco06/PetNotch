import AppKit
import PetCore
@testable import ProjectIsland
import Testing

@Suite("Dibujo de la mascota")
struct PetRendererTests {
    private let sprites: PetSprites
    private let stage: PetStage
    private let window: NSWindow
    private let root: CALayer
    private let renderer: CALayerPetRenderer

    init() throws {
        sprites = try PetAssetManager.load(miloFolder)
        stage = PetStage(geometry: try farAway(), manifest: sprites.manifest, renderPixels: nil)
        let view = PetView()
        window = OverlayPanel(level: .pet)
        window.contentView = view
        window.setFrame(stage.window, display: false)
        root = try #require(view.layer)
        renderer = CALayerPetRenderer(stage: stage, in: root)
        window.orderFrontRegardless()
        CATransaction.flush()
    }

    private func clip(_ state: PetState) throws -> PetSprites.Clip { try #require(sprites.clips[state]) }

    /// Todas las animaciones en marcha.
    private func animations(in layer: CALayer? = nil) -> [String] {
        let layer = layer ?? root
        return (layer.animationKeys() ?? []) + (layer.sublayers ?? []).flatMap { animations(in: $0) }
    }

    @Test("Empieza escondida tras el notch y sin animaciones")
    func initial() {
        #expect(renderer.x == 0)
        #expect(animations().isEmpty)
        #expect(root.sublayers?.first?.isHidden == true)
    }

    @Test("Ocupa solo el dibujo recortado, pisando el suelo y en la rejilla", arguments: PetManifest.required)
    func spriteFrame(state: PetState) throws {
        let clip = try clip(state)
        renderer.play(clip, rate: 1)
        for facing in [PetFacing.right, .left] {
            renderer.face(facing)
            let frame = renderer.spriteFrame
            #expect(frame.size == CGSize(width: clip.bounds.width * 1.5, height: clip.bounds.height * 1.5))
            #expect(frame.minY == stage.origin.y)
            #expect(frame.maxY <= stage.window.height)
            #expect(frame.minX * 2 == (frame.minX * 2).rounded())
        }
    }

    @Test("Mirar a la izquierda refleja el dibujo dentro del mismo lienzo")
    func mirroring() throws {
        renderer.play(try clip(.idle), rate: 1)
        let right = renderer.spriteFrame
        renderer.face(.left)
        let left = renderer.spriteFrame
        #expect(right.midX - stage.origin.x == stage.origin.x - left.midX)
    }

    @Test("Un paseo avanza sin retroceder y termina en su destino")
    func walking() async throws {
        renderer.play(try clip(.walk), rate: 1)
        renderer.move(to: 40, duration: 0.25)
        CATransaction.flush()
        #expect(renderer.x < 40)
        var seen: [Int] = []
        try await eventually {
            seen.append(renderer.x)
            return renderer.x == 40
        }
        #expect(seen == seen.sorted())
        try await eventually { animations() == ["frames"] }
        #expect(renderer.x == 40)
    }

    /// Dónde está en cada paso del paseo en marcha, y en qué segundo llega.
    private func walk() throws -> (columns: [Int], times: [TimeInterval]) {
        let walk = try #require(root.sublayers?.first?.animation(forKey: "walk") as? CAKeyframeAnimation)
        let positions = try #require(walk.values as? [CGFloat])
        return (
            positions.map { Int((($0 - stage.origin.x) / stage.pixel).rounded()) },
            try #require(walk.keyTimes).map { $0.doubleValue * walk.duration }
        )
    }

    @Test("Avanza a la vez que cambia de fotograma: los pies no resbalan", arguments: [40, 41, 3, 1], [1.0, 2.5])
    func stepsFollowFrames(distance: Int, rate: Double) throws {
        let clip = try clip(.walk)
        let duration = Double(distance) / (try #require(clip.speed) * rate)
        renderer.play(clip, rate: rate)
        renderer.move(to: distance, duration: duration)

        let frame = clip.duration / rate / Double(clip.steps.count)
        let (columns, times) = try walk()
        #expect(columns == stride(from: 2, to: distance, by: 2) + [distance])
        #expect(times.count == columns.count + 1)
        #expect(times.last == duration)
        for (i, time) in times.dropLast().enumerated() { #expect(abs(time - Double(i) * frame) < 1e-9) }
    }

    @Test("Si con otro arte la zancada no es exacta, sigue en píxeles enteros")
    func unevenStride() throws {
        let clip = try clip(.walk)
        let slow = PetSprites.Clip(
            image: clip.image, bounds: clip.bounds, steps: clip.steps, duration: clip.duration,
            loops: true, laps: nil, mirrors: true, speed: 12
        )
        renderer.move(to: 20, duration: 0)
        renderer.play(slow, rate: 1)
        renderer.move(to: 13, duration: 7.0 / 12)
        #expect(try walk().columns == [18, 17, 15, 14, 13])
    }

    @Test("Interrumpirlo la deja donde se la ve")
    func interruption() async throws {
        renderer.play(try clip(.walk), rate: 1)
        renderer.move(to: 100, duration: 5)
        CATransaction.flush()
        try await eventually { renderer.x > 2 }
        let before = renderer.x
        renderer.stop()
        #expect((before...before + 2).contains(renderer.x))
        #expect(renderer.x < 100)
        #expect(!animations().contains("walk"))
    }

    @Test("Interrumpirlo antes de que se dibuje la deja donde estaba, no en el destino")
    func immediateInterruption() throws {
        let renderer = CALayerPetRenderer(stage: stage, in: CALayer())
        renderer.play(try clip(.walk), rate: 1)
        renderer.move(to: 100, duration: 5)
        #expect(renderer.x == 0)
        renderer.stop()
        #expect(renderer.x == 0)
    }

    @Test("Tampoco salta al destino si ya se la estaba viendo")
    func immediateInterruptionWhileShown() async throws {
        renderer.play(try clip(.idle), rate: 1)
        renderer.move(to: 80, duration: 0)
        CATransaction.flush()
        try await Task.sleep(for: .milliseconds(100))
        #expect(renderer.x == 80)
        renderer.play(try clip(.walk), rate: 1)
        renderer.move(to: 20, duration: 5)
        #expect(renderer.x == 80)
        renderer.stop()
        #expect(renderer.x == 80)
    }

    @Test("Escondida no anima nada y conserva el sitio")
    func hiding() throws {
        renderer.play(try clip(.idle), rate: 1)
        renderer.move(to: 80, duration: 0)
        renderer.hide()
        #expect(!animations().contains("frames") && !animations().contains("walk"))
        #expect(root.sublayers?.first?.isHidden == true)
        #expect(renderer.x == 80)
    }

    @Test("La reacción se ve una vez y se queda en el último fotograma")
    func oneShot() throws {
        let clip = try clip(.react)
        renderer.play(clip, rate: 1)
        let sprite = try #require(root.sublayers?.first?.sublayers?.first)
        #expect(sprite.contentsRect == clip.steps.last)
        #expect(sprite.animation(forKey: "frames")?.repeatCount == 1)
    }

    @Test("Dormida respira un rato y se queda quieta: después no se dibuja nada")
    func settles() throws {
        let clip = try clip(.sleep)
        renderer.play(clip, rate: 1)
        let sprite = try #require(root.sublayers?.first?.sublayers?.first)
        #expect(sprite.animation(forKey: "frames")?.repeatCount == 6)
        // Lo que queda al terminar es lo mismo con lo que empieza cada vuelta: no da un salto.
        #expect(sprite.contentsRect == clip.steps.first)
        renderer.play(try self.clip(.idle), rate: 1)
        #expect(sprite.animation(forKey: "frames")?.repeatCount == .infinity)
    }

    @Test("Un fotograma repetido no cuenta como cambio", arguments: [(PetState.idle, 24), (.sleep, 4), (.walk, 6)])
    func repeatedFrames(state: PetState, changes: Int) throws {
        renderer.play(try clip(state), rate: 1)
        let sprite = try #require(root.sublayers?.first?.sublayers?.first)
        let frames = try #require(sprite.animation(forKey: "frames") as? CAKeyframeAnimation)
        let values = try #require(frames.values as? [NSValue])
        #expect(values.count == changes)
        #expect(zip(values, values.dropFirst()).allSatisfy { $0 != $1 })
        #expect(frames.keyTimes?.count == changes + 1)
    }

    @Test("Quieta es una pose: ni fotogramas ni paseo")
    func still() throws {
        renderer.play(try clip(.idle), rate: 0)
        renderer.move(to: 90, duration: 0)
        #expect(renderer.x == 90)
        #expect(!animations().contains("frames") && !animations().contains("walk"))
    }

    /// Con el compositor real, cada píxel de arte debe salir como un cuadrado de 3 × 3 píxeles
    /// del mismo color: nítido y en la rejilla.
    @Test("Los píxeles salen nítidos, también a mitad de un paseo", arguments: [PetFacing.right, .left], [false, true])
    func sharpness(facing: PetFacing, walking: Bool) throws {
        // Fuera de la ventana: el compositor necesita las capas para él solo.
        let root = CALayer()
        let renderer = CALayerPetRenderer(stage: stage, in: root)
        renderer.play(try clip(walking ? .walk : .idle), rate: 1)
        renderer.face(facing)
        renderer.move(to: 80, duration: 0)
        if walking { renderer.move(to: 110, duration: 3) }
        root.removeAllAnimations()
        let raster = try Compositor(root, size: stage.window.size)
            .picture(at: CACurrentMediaTime() + (walking ? 1.234 : 0))

        let ink = try #require(raster.inkedArea)
        let left = Int(ink.minX * 2), top = Int(ink.minY * 2)
        #expect(Int(ink.maxY * 2) == Int((stage.window.height - stage.origin.y) * 2))
        // El borde izquierdo cae en la rejilla de píxeles de arte que pasa por el centro del notch.
        #expect((left - Int(stage.origin.x * 2)) % 3 == 0)
        #expect(Int(ink.width * 2) % 3 == 0 && Int(ink.height * 2) % 3 == 0)
        for y in stride(from: top, to: top + Int(ink.height * 2), by: 3) {
            for x in stride(from: left, to: left + Int(ink.width * 2), by: 3) {
                let alpha = raster.alpha(x, y)
                #expect(alpha == 0 || alpha == 255)
                for dy in 0..<3 { for dx in 0..<3 {
                    #expect(raster.alpha(x + dx, y + dy) == alpha && raster.color(x + dx, y + dy) == raster.color(x, y))
                } }
            }
        }
    }

    @Test("Un notch dibujado la tapa entera al esconderse, aunque la isla esté apagada")
    func drawnNotch() throws {
        let stage = PetStage(geometry: try farAwayWithoutNotch(), manifest: sprites.manifest, renderPixels: nil)
        func picture(at x: Int) throws -> Raster {
            let root = CALayer()
            let renderer = CALayerPetRenderer(stage: stage, in: root)
            renderer.play(try clip(.idle), rate: 1)
            renderer.move(to: x, duration: 0)
            root.removeAllAnimations()
            return try Compositor(root, size: stage.window.size).picture()
        }
        let notch = stage.geometry.notchFrame(in: stage.window)
        let behind = try picture(at: 0)
        // Solo el notch, con las dos curvas que lo unen con el borde de la pantalla.
        #expect(behind.inkedArea == notch.insetBy(dx: -6, dy: 0))
        for y in 0..<Int(notch.height * 2) - 20 {
            for x in stride(from: Int(notch.minX * 2), to: Int(notch.maxX * 2), by: 3) {
                #expect(behind.alpha(x, y) == 255 && behind.color(x, y) == 0)
            }
        }
        let spot = try #require(stage.zone(gap: 1000).spots.last).lowerBound
        let beside = try #require(try picture(at: spot).inkedArea)
        #expect(beside.maxX > notch.maxX + 20)
        #expect(beside.maxY == notch.maxY)
    }

    /// Que en esa columna se vea justo ese trozo de la tira.
    private func check(_ raster: Raster, shows step: CGRect, of clip: PetSprites.Clip, at x: Int) throws {
        let sheet = try Raster(clip.image)
        let left = Int((stage.origin.x + (CGFloat(x) - 16 + clip.bounds.minX) * 1.5) * 2)
        let top = Int((stage.window.height - stage.origin.y) * 2) - Int(clip.bounds.height) * 3
        let column = Int((step.minX * CGFloat(clip.image.width)).rounded())
        for y in 0..<clip.image.height {
            for x in 0..<Int(clip.bounds.width) {
                #expect(raster.alpha(left + x * 3 + 1, top + y * 3 + 1) == sheet.alpha(column + x, y))
            }
        }
    }

    @Test("Cada fotograma enseña su trozo de la tira", arguments: [PetState.idle, .walk, .play, .sleep])
    func framesOverTime(state: PetState) throws {
        let clip = try clip(state)
        let root = CALayer()
        let renderer = CALayerPetRenderer(stage: stage, in: root)
        renderer.move(to: 80, duration: 0)
        renderer.play(clip, rate: 1)
        root.removeAllAnimations()
        let compositor = try Compositor(root, size: stage.window.size)
        let start = CACurrentMediaTime(), frame = clip.duration / Double(clip.steps.count)
        for (i, step) in clip.steps.enumerated() {
            // A mitad de cada paso, para no depender de cuándo empezó exactamente.
            try check(compositor.picture(at: start + (Double(i) + 0.5) * frame), shows: step, of: clip, at: 80)
        }
    }

    @Test("Andando, cada fotograma sale en su sitio")
    func walkOverTime() throws {
        let clip = try clip(.walk)
        let root = CALayer()
        let renderer = CALayerPetRenderer(stage: stage, in: root)
        renderer.move(to: 80, duration: 0)
        renderer.play(clip, rate: 1)
        renderer.move(to: 110, duration: 30.0 / 16)
        root.removeAllAnimations()
        let compositor = try Compositor(root, size: stage.window.size)
        let start = CACurrentMediaTime(), frame = clip.duration / Double(clip.steps.count)
        for i in 0..<15 {
            let picture = try compositor.picture(at: start + (Double(i) + 0.5) * frame)
            try check(picture, shows: clip.steps[i % clip.steps.count], of: clip, at: 80 + 2 * (i + 1))
        }
    }
}
