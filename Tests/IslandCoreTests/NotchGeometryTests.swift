import CoreGraphics
import IslandCore
import Testing

/// MacBook Air 15" M5 a 1710 × 1107, medido el 2026-12-22.
private func airMetrics(origin: CGPoint = .zero) -> ScreenMetrics {
    ScreenMetrics(
        frame: CGRect(origin: origin, size: CGSize(width: 1710, height: 1107)),
        topInset: 33,
        leftAuxWidth: 763,
        rightAuxWidth: 762,
        scale: 2
    )
}

/// Ancho impar: el centro de la pantalla cae en medio punto.
private let oddWidthMetrics = ScreenMetrics(
    frame: CGRect(x: 0, y: 0, width: 1147, height: 745),
    topInset: 22,
    leftAuxWidth: 511,
    rightAuxWidth: 512,
    scale: 2
)

/// Pantallas reales y supuestas: lados iguales y distintos, con decimales y fuera del origen.
private let screens: [ScreenMetrics] = [
    airMetrics(),
    airMetrics(origin: CGPoint(x: -1710, y: -200)),
    oddWidthMetrics,
    ScreenMetrics(frame: CGRect(x: 0, y: 0, width: 1440, height: 932), topInset: 28, leftAuxWidth: 642, rightAuxWidth: 642, scale: 2),
    ScreenMetrics(frame: CGRect(x: 0, y: 0, width: 1920, height: 1243), topInset: 37.5, leftAuxWidth: 856.5, rightAuxWidth: 855.25, scale: 2),
    ScreenMetrics(frame: CGRect(x: 100.5, y: 50.5, width: 1280, height: 828), topInset: 25, leftAuxWidth: 571, rightAuxWidth: 570, scale: 2),
]

private let panelSize = CGSize(width: 480, height: 260)

@Suite("Posición del notch")
struct NotchPositionTests {
    @Test("Equipo real")
    func referenceMac() throws {
        let geometry = try #require(NotchGeometry(airMetrics()))
        // El hueco que deja macOS va de 763 a 948. El notch físico no llega a 947.
        #expect(geometry.notch == CGRect(x: 763, y: 1074, width: 184, height: 33))
    }

    @Test("Centrado en la pantalla, sin salirse del hueco que deja macOS", arguments: screens)
    func centered(metrics: ScreenMetrics) throws {
        let notch = try #require(NotchGeometry(metrics)).notch
        #expect(notch.midX == metrics.frame.midX)
        #expect(notch.minX >= metrics.frame.minX + (try #require(metrics.leftAuxWidth)))
        #expect(notch.maxX <= metrics.frame.maxX - (try #require(metrics.rightAuxWidth)))
    }

    @Test("Da igual en qué lado redondee macOS")
    func roundingSide() {
        var mirrored = airMetrics()
        mirrored.leftAuxWidth = 762
        mirrored.rightAuxWidth = 763
        #expect(NotchGeometry(mirrored) != nil)
        #expect(NotchGeometry(mirrored) == NotchGeometry(airMetrics()))
    }

    @Test("Sigue a la pantalla cuando no empieza en (0, 0)", arguments: [
        CGPoint(x: -1710, y: 0),      // integrada a la izquierda de la principal
        CGPoint(x: 2560, y: 333),     // a la derecha
        CGPoint(x: 425, y: -1107),    // debajo
        CGPoint(x: -300, y: 1440),    // encima
    ])
    func secondaryScreen(origin: CGPoint) throws {
        let base = try #require(NotchGeometry(airMetrics()))
        let moved = try #require(NotchGeometry(airMetrics(origin: origin)))
        #expect(moved.notch == base.notch.offsetBy(dx: origin.x, dy: origin.y))
    }

    @Test("Sin notch", arguments: [
        (0, nil, nil),        // monitor externo
        (33, nil, nil),       // franja superior sin zonas laterales
        (0, 763, 762),        // zonas laterales sin franja
        (33, 0, 762),         // falta un lado
        (33, 855, 855),       // no queda hueco para el notch
        (33, 900, 900),       // datos imposibles
        (33, 600, 900),       // el hueco no incluye el centro
    ] as [(CGFloat, CGFloat?, CGFloat?)])
    func noNotch(topInset: CGFloat, left: CGFloat?, right: CGFloat?) {
        var metrics = airMetrics()
        metrics.topInset = topInset
        metrics.leftAuxWidth = left
        metrics.rightAuxWidth = right
        #expect(NotchGeometry(metrics) == nil)
    }
}

@Suite("Ventana alrededor del notch")
struct PanelFrameTests {
    @Test("Usa puntos enteros y contiene el notch", arguments: screens)
    func integralAndContainsNotch(metrics: ScreenMetrics) throws {
        let geometry = try #require(NotchGeometry(metrics))
        let panel = geometry.panelFrame(size: panelSize)
        #expect(panel == panel.integral)
        #expect(panel.size == panelSize)
        #expect(panel.contains(geometry.notch))
        #expect(abs(panel.midX - geometry.notch.midX) <= 0.5)
    }

    @Test("El notch local devuelve la posición global exacta", arguments: screens)
    func localFrameIsExact(metrics: ScreenMetrics) throws {
        let geometry = try #require(NotchGeometry(metrics))
        let panel = geometry.panelFrame(size: panelSize)
        let local = geometry.notchFrame(in: panel)
        #expect(panel.minX + local.minX == geometry.notch.minX)
        #expect(panel.maxY - local.minY == geometry.notch.maxY)
        #expect(local.size == geometry.notch.size)
    }

    @Test("Pegada al borde superior")
    func flushWithTop() throws {
        let geometry = try #require(NotchGeometry(airMetrics()))
        #expect(geometry.panelFrame(size: panelSize) == CGRect(x: 615, y: 847, width: 480, height: 260))
        #expect(geometry.notchFrame(in: geometry.panelFrame(size: panelSize)).minY == 0)
    }

    @Test("Con el centro en medio punto, la ventana se redondea y el notch local lo compensa")
    func halfPointCenter() throws {
        let geometry = try #require(NotchGeometry(oddWidthMetrics))
        let panel = geometry.panelFrame(size: panelSize)
        #expect(geometry.notch.midX == 573.5)
        #expect(panel.midX == 574)
        #expect(geometry.notchFrame(in: panel).midX == panel.width / 2 - 0.5)
    }
}

@Suite("Hueco libre a la derecha")
struct TrailingGapTests {
    private func item(_ x: CGFloat, y: CGFloat = 1073) -> CGRect {
        CGRect(x: x, y: y, width: 38, height: 34)
    }

    @Test("Llega hasta el icono más cercano")
    func nearestItem() throws {
        let geometry = try #require(NotchGeometry(airMetrics()))
        #expect(geometry.trailingGap(before: [item(1287), item(1211), item(1249)]) == 264)
    }

    @Test("Es 0 si no hay nada a la vista")
    func unknown() throws {
        let geometry = try #require(NotchGeometry(airMetrics()))
        #expect(geometry.trailingGap(before: []) == 0)
        #expect(geometry.trailingGap(before: [], whenEmpty: .infinity) == .infinity)
        #expect(geometry.trailingGap(before: [item(1211)], whenEmpty: .infinity) == 264)
    }

    @Test("Distingue una barra de menús oculta de una a la vista", arguments: [
        (1073, true),   // en su sitio
        (1090, true),   // a medio esconder
        (1107, false),  // fuera, por arriba
        (2513, false),  // la de otra pantalla
    ] as [(CGFloat, Bool)])
    func menuBar(y: CGFloat, isVisible: Bool) throws {
        let geometry = try #require(NotchGeometry(airMetrics()))
        #expect(geometry.hasMenuBar([CGRect(x: 0, y: y, width: 1710, height: 34)]) == isVisible)
        #expect(!geometry.hasMenuBar([]))
    }

    @Test("Es 0 si un icono toca el notch")
    func overlapping() throws {
        let geometry = try #require(NotchGeometry(airMetrics()))
        #expect(geometry.trailingGap(before: [item(930)]) == 0)
    }

    @Test("Ignora la izquierda del notch y otras pantallas")
    func ignoresElsewhere() throws {
        let geometry = try #require(NotchGeometry(airMetrics()))
        let left = item(400)
        let screenOnTheRight = item(1800)
        let screenAbove = item(1000, y: 2513)
        #expect(geometry.trailingGap(before: [left, screenOnTheRight, screenAbove]) == 0)
        #expect(geometry.trailingGap(before: [left, screenOnTheRight, screenAbove, item(1211)]) == 264)
    }
}

/// Una pantalla sin notch.
private func plain(_ width: CGFloat, _ height: CGFloat, origin: CGPoint = .zero, scale: CGFloat = 2) -> ScreenMetrics {
    ScreenMetrics(
        frame: CGRect(origin: origin, size: CGSize(width: width, height: height)),
        topInset: 0, leftAuxWidth: nil, rightAuxWidth: nil, scale: scale
    )
}

@Suite("Notch dibujado")
struct DrawnNotchTests {
    @Test("Sin notch en ninguna pantalla, va en la principal y mide como su barra de menús")
    func mainScreen() throws {
        // Un MacBook Neo con un monitor al lado.
        let screens = [plain(1408, 881), plain(1920, 1080, origin: CGPoint(x: 1408, y: 0), scale: 1)]
        let geometry = try #require(NotchGeometry.choose(from: screens, menuBarHeight: 31))
        #expect(geometry.isDrawn)
        #expect(geometry.screen == screens[0].frame)
        #expect(geometry.notch == CGRect(x: 628, y: 851, width: 152, height: 30))
    }

    @Test("Si alguna tiene notch, gana el de verdad aunque no sea la principal")
    func realNotchWins() throws {
        let air = airMetrics(origin: CGPoint(x: -1710, y: 0))
        let geometry = try #require(NotchGeometry.choose(from: [plain(1920, 1080), air], menuBarHeight: 31))
        #expect(!geometry.isDrawn)
        #expect(geometry == NotchGeometry(air))
    }

    @Test("Sin pantallas no hay dónde ponerla")
    func noScreens() { #expect(NotchGeometry.choose(from: [], menuBarHeight: 31) == nil) }

    @Test("En la pantalla de un MacBook Air sale igual que el suyo")
    func sameAsReal() throws {
        let drawn = try #require(NotchGeometry.choose(from: [plain(1710, 1107)], menuBarHeight: 34))
        let real = try #require(NotchGeometry(airMetrics()))
        #expect(drawn.notch == real.notch)
    }

    @Test("Centrado, en puntos enteros y sin crecer en las pantallas grandes", arguments: [
        (1204, 753), (1408, 881), (1440, 900), (1920, 1080), (2240, 1260), (3440, 1440), (1080, 1920),
    ] as [(CGFloat, CGFloat)])
    func sizes(width: CGFloat, height: CGFloat) throws {
        let screen = plain(width, height, origin: CGPoint(x: -300, y: 40))
        let geometry = try #require(NotchGeometry.choose(from: [screen], menuBarHeight: 25))
        #expect(geometry.notch == geometry.notch.integral)
        #expect(geometry.notch.midX == screen.frame.midX)
        #expect(geometry.notch.maxY == screen.frame.maxY)
        #expect(geometry.notch.width <= 184)
        #expect(abs(geometry.notch.width - min(184, width * 0.108)) <= 1)
    }
}
