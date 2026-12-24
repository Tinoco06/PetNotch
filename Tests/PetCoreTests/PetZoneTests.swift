import PetCore
import Testing

@Suite("Zona de la mascota")
struct PetZoneTests {
    /// Bordes del lienzo en puntos desde el centro del notch.
    private func edges(_ x: Int, petWidth: Int, pixel: Double) -> (left: Double, right: Double) {
        (Double(x) * pixel - Double(petWidth) * pixel / 2, Double(x) * pixel + Double(petWidth) * pixel / 2)
    }

    @Test("En el equipo real cabe entera a los dos lados")
    func real() {
        #expect(PetZone.real.range == -78...133)
        #expect(PetZone.real.spots == [-78 ... -78, 78...133])
    }

    @Test("Se para solo donde cabe entera", arguments: [
        (12.0, nil), (30.0, nil), (48.0, nil), (50.0, 78...78), (60.0, 78...85),
    ])
    func whole(right: Double, spot: ClosedRange<Int>?) {
        let zone = PetZone(notchWidth: 184, left: 0, right: right, petWidth: 32, pixel: 1.5)
        #expect(zone.spots == (spot.map { [$0] } ?? []))
        #expect(zone.range.lowerBound <= 0)
    }

    @Test("Parada, el notch no le tapa ni un píxel", arguments: [1.0, 1.5, 2], [184.0, 185, 160])
    func neverUnderTheNotch(pixel: Double, notchWidth: Double) {
        for right in stride(from: 0.0, through: 140, by: 3) {
            let zone = PetZone(notchWidth: notchWidth, left: right, right: right, petWidth: 32, pixel: pixel)
            for x in zone.spots.flatMap({ Array($0) }) {
                let (left, right) = edges(x, petWidth: 32, pixel: pixel)
                #expect(left >= notchWidth / 2 || right <= -notchWidth / 2)
            }
        }
    }

    @Test("Sin espacio se queda tras el notch", arguments: [0.0, 5, 11.9, -8])
    func noRoom(right: Double) {
        let zone = PetZone(notchWidth: 184, left: 0, right: right, petWidth: 32, pixel: 1.5)
        #expect(zone.spots.isEmpty)
        #expect(zone.range.contains(0))
    }

    @Test("Con las alas fuera se para más allá de ellas, y solo si cabe")
    func wings() {
        #expect(PetZone.winged.range == PetZone.real.range)
        #expect(PetZone.winged.spots == [118...133])
        #expect(edges(118, petWidth: 32, pixel: 1.5).left >= 92 + 60)
        for right in stride(from: 0.0, through: 107, by: 7) {
            let zone = PetZone(notchWidth: 184, left: 50, right: right, leftCover: 36, rightCover: 60, petWidth: 32, pixel: 1.5)
            #expect(zone.spots.isEmpty)
        }
    }

    @Test("Un notch más estrecho que ella no la esconde, así que no sale")
    func narrowNotch() {
        #expect(PetZone(notchWidth: 40, left: 50, right: 140, petWidth: 32, pixel: 1.5).spots.isEmpty)
    }

    @Test("Nunca pisa los iconos ni se aleja más de lo permitido", arguments: [1.0, 1.5, 2], [184.0, 185, 160, 40])
    func neverOverflows(pixel: Double, notchWidth: Double) {
        for left in stride(from: 0.0, through: 60, by: 7) {
            for right in stride(from: 0.0, through: 140, by: 5) {
                let zone = PetZone(notchWidth: notchWidth, left: left, right: right, petWidth: 32, pixel: pixel)
                for spot in zone.spots {
                    #expect(edges(spot.lowerBound, petWidth: 32, pixel: pixel).left >= -notchWidth / 2 - left - 0.001)
                    #expect(edges(spot.upperBound, petWidth: 32, pixel: pixel).right <= notchWidth / 2 + right + 0.001)
                    #expect(zone.range.contains(spot.lowerBound) && zone.range.contains(spot.upperBound))
                }
            }
        }
    }
}
