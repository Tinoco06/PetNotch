/// Por dónde se mueve la mascota: la franja de la barra de menús a los lados del notch.
///
/// Todo va en píxeles de arte desde el centro del notch, y la posición es la del centro de la
/// mascota. Al ser enteros, el dibujo cae siempre en la rejilla y no se emborrona.
public struct PetZone: Sendable, Equatable {
    /// Hasta dónde puede llegar sin salirse, ni siquiera en parte.
    public let range: ClosedRange<Int>
    /// Dónde puede pararse: entera a la vista. A medias tras el notch parecería un fallo del dibujo.
    public let spots: [ClosedRange<Int>]
    /// Tras el notch, entera.
    let behindNotch: ClosedRange<Int>

    /// Un paseo más corto que esto no parece un paseo.
    static let leastTravel = 16

    /// - Parameters:
    ///   - notchWidth, left, right: ancho del notch y espacio libre a cada lado, en puntos.
    ///   - leftCover, rightCover: lo que tapan las alas de la isla a cada lado, en puntos. Es como si el
    ///     notch fuera más ancho: ahí se puede esconder, pero no pararse.
    ///   - petWidth: ancho del lienzo, en píxeles de arte.
    ///   - pixel: puntos que mide un píxel de arte.
    public init(
        notchWidth: Double, left: Double, right: Double, leftCover: Double = 0, rightCover: Double = 0, petWidth: Int, pixel: Double
    ) {
        let notchHalf = notchWidth / 2 / pixel
        let petHalf = Double(petWidth) / 2
        let left = max(0, left / pixel), right = max(0, right / pixel)

        // Un notch más estrecho que ella no la podría esconder.
        guard notchHalf >= petHalf else {
            (range, spots, behindNotch) = (0...0, [], 0...0)
            return
        }

        // Sin espacio a los lados, se queda tras el notch.
        let lower = Int((-notchHalf - left + petHalf).rounded(.up))
        let upper = Int((notchHalf + right - petHalf).rounded(.down))
        range = min(lower, 0)...max(upper, 0)

        let hidden = Int((notchHalf - petHalf).rounded(.down))
        let leftCover = leftCover / pixel, rightCover = rightCover / pixel
        behindNotch = -(hidden + Int(leftCover))...(hidden + Int(rightCover))

        // Donde no cabe entera, no se para.
        let clearLeft = Int((notchHalf + leftCover + petHalf).rounded(.up))
        let clearRight = Int((notchHalf + rightCover + petHalf).rounded(.up))
        var spots: [ClosedRange<Int>] = []
        if range.lowerBound <= -clearLeft { spots.append(range.lowerBound ... -clearLeft) }
        if range.upperBound >= clearRight { spots.append(clearRight...range.upperBound) }
        self.spots = spots
    }

    func isSpot(_ x: Int) -> Bool { spots.contains { $0.contains(x) } }

    func clamp(_ x: Int) -> Int { min(max(x, range.lowerBound), range.upperBound) }

    /// El sitio más cercano en el que ya no se la ve.
    func shelter(from x: Int) -> Int { x < 0 ? behindNotch.lowerBound : behindNotch.upperBound }

    /// Un sitio al que ir desde `x`, o `nil` si no hay ninguno que merezca el paseo.
    ///
    /// Nunca al otro lado del notch: cruzarlo serían varios segundos de animación que nadie ve.
    /// Para cambiar de lado se esconde, y luego sale por el otro.
    func destination(from x: Int, using random: inout some RandomNumberGenerator) -> Int? {
        let isHidden = behindNotch.contains(x)
        let candidates = spots
            .filter { isHidden || ($0.lowerBound < 0) == (x < 0) }
            .flatMap { Array($0) }
            .filter { abs($0 - x) >= Self.leastTravel }
        return candidates.randomElement(using: &random)
    }
}
