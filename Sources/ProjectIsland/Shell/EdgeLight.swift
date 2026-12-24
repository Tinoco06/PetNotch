import AppKit
import IslandCore

/// Una luz que sube por el borde de la pantalla y entra en el notch. La usa el cargador.
///
/// Ocurre unas pocas veces al día y dura segundo y medio. El resto del tiempo no existe: ni ventana,
/// ni capas, ni avisos pendientes.
final class EdgeLight {
    /// Lo que tarda en llegar al notch, y luego en vaciarse dentro de él.
    static let travel: TimeInterval = 0.9, drain: TimeInterval = 0.55

    /// De fuera adentro: el resplandor, en capas que se suman para que no haga escalones, y la barra.
    /// No se usa una sombra porque habría que desenfocar media pantalla en cada fotograma.
    private static let strokes: [(width: CGFloat, opacity: Float)] = [
        (30, 0.04), (25, 0.05), (20, 0.06), (16, 0.08), (12, 0.11), (8, 0.16), (4, 1),
    ]
    private static let headSize: CGFloat = 34

    private var panel: OverlayPanel?
    private var arrived: (() -> Void)?
    private lazy var alarm = Alarm { [weak self] in self?.alarmRang() }

    var isRunning: Bool { panel != nil }

    /// - Parameter arrived: se llama una vez, cuando la luz llega al notch.
    func run(_ color: NSColor, to geometry: NotchGeometry, showsInFullScreen: Bool, arrived: @escaping () -> Void) {
        stop()
        let route = Self.route(to: geometry)
        let panel = OverlayPanel(level: .pet)
        panel.showsInFullScreen = showsInFullScreen
        let view = NSView(frame: CGRect(origin: .zero, size: route.frame.size))
        view.layer = Self.layer(route, color: color, scale: geometry.scale, start: CACurrentMediaTime())
        view.wantsLayer = true
        panel.contentView = view
        panel.setFrame(route.frame, display: true)
        panel.orderFrontRegardless()
        self.panel = panel
        self.arrived = arrived
        alarm.set(.now + .seconds(Self.travel))
    }

    /// La quita sin esperar a que termine. Si no había llegado, ya no avisa.
    func stop() {
        alarm.set(nil)
        arrived = nil
        panel?.orderOut(nil)
        panel?.close()
        panel = nil
    }

    private func alarmRang() {
        guard let arrived else { return stop() }
        self.arrived = nil
        // Un poco más de lo que dura: cortarla antes se vería.
        alarm.set(.now + .seconds(Self.drain + 0.1))
        arrived()
    }

    // MARK: Dibujo

    static func route(to geometry: NotchGeometry) -> EdgeRoute {
        EdgeRoute(to: geometry, inset: 2, cornerRadius: 12, reach: 10)
    }

    /// - Parameter start: instante en que sale, como `CACurrentMediaTime()`.
    static func layer(_ route: EdgeRoute, color: NSColor, scale: CGFloat, start: TimeInterval) -> CALayer {
        let root = CALayer()
        root.frame = CGRect(origin: .zero, size: route.frame.size)
        for stroke in strokes {
            let bar = CAShapeLayer()
            bar.frame = root.bounds
            bar.contentsScale = scale
            bar.path = route.path
            bar.fillColor = nil
            bar.strokeColor = color.cgColor
            bar.lineWidth = stroke.width
            bar.opacity = stroke.opacity
            // Donde queda al final: vacía. Así no hay nada que retirar.
            bar.strokeStart = 1
            bar.add(animation("strokeEnd", from: 0, to: 1, start: start, duration: travel, .init(controlPoints: 0.5, 0, 0.3, 1)), forKey: "llega")
            bar.add(animation("strokeStart", from: 0, to: 1, start: start + travel, duration: drain, .init(name: .easeIn)), forKey: "entra")
            root.addSublayer(bar)
        }
        root.addSublayer(head(route, color: color, start: start))
        return root
    }

    private static func animation(
        _ key: String, from: CGFloat, to: CGFloat, start: TimeInterval, duration: TimeInterval, _ timing: CAMediaTimingFunction
    ) -> CABasicAnimation {
        let animation = CABasicAnimation(keyPath: key)
        animation.fromValue = from
        animation.toValue = to
        animation.beginTime = start
        animation.duration = duration
        animation.timingFunction = timing
        // Hasta que empieza, enseña su primer valor y no el del final.
        animation.fillMode = .backwards
        return animation
    }

    /// El destello que va delante. Recorre el mismo camino, con el mismo ritmo.
    private static func head(_ route: EdgeRoute, color: NSColor, start: TimeInterval) -> CALayer {
        let head = CAGradientLayer()
        head.type = .radial
        head.colors = [NSColor.white.cgColor, color.withAlphaComponent(0.7).cgColor, color.withAlphaComponent(0).cgColor]
        head.locations = [0, 0.25, 1]
        head.startPoint = CGPoint(x: 0.5, y: 0.5)
        head.endPoint = CGPoint(x: 1, y: 1)
        head.bounds = CGRect(x: 0, y: 0, width: headSize, height: headSize)
        head.opacity = 0

        let move = CAKeyframeAnimation(keyPath: "position")
        move.path = route.path
        move.calculationMode = .paced
        move.timingFunction = .init(controlPoints: 0.5, 0, 0.3, 1)
        let glow = CABasicAnimation(keyPath: "opacity")
        glow.fromValue = 1
        glow.toValue = 1
        let group = CAAnimationGroup()
        group.animations = [move, glow]
        group.beginTime = start
        group.duration = travel
        for animation in [move, glow] { animation.duration = travel }
        head.add(group, forKey: "avanza")
        return head
    }
}
