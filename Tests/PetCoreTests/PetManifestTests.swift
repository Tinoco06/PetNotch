import Foundation
import PetCore
import Testing

@Suite("Manifiesto")
struct PetManifestTests {
    @Test("Lee el formato documentado")
    func decoding() throws {
        let json = """
        { "id": "milo", "name": "Milo", "canvas": [32, 22], "clips": {
            "idle": { "file": "idle.png", "frames": 6, "fps": 4, "loop": true, "sequence": [0, 1, 2, 3, 0, 4] },
            "walk": { "file": "walk.png", "frames": 6, "fps": 8, "loop": true, "speed": 16 } } }
        """
        let manifest = try JSONDecoder().decode(PetManifest.self, from: Data(json.utf8))
        #expect((manifest.width, manifest.height) == (32, 22))
        #expect(manifest[.idle]?.order == [0, 1, 2, 3, 0, 4])
        #expect(manifest[.idle]?.duration == .seconds(1.5))
        #expect(manifest[.walk]?.order == [0, 1, 2, 3, 4, 5])
        #expect(manifest[.walk]?.speed == 16)
        #expect(manifest[.play] == nil)
    }

    @Test("Acepta a Milo, también con clips que esta versión no usa")
    func valid() throws {
        try milo.validate()
        try futureMilo.validate()
        var other = milo
        other.clips["yawn"] = .init(file: "yawn.png", frames: 3, fps: 4, loop: false)
        try other.validate()
    }

    @Test("Explica qué está mal", arguments: [
        ("canvas", "El lienzo"), ("missing", "Falta el clip «sleep»"), ("frames", "«idle» necesita"), ("fps", "«idle» necesita"),
        ("sequence", "«idle» nombra"), ("empty", "«idle» nombra"), ("path", "«idle» tiene"), ("speed", "«walk» y «run»"), ("laps", "«idle» necesita al menos"),
    ])
    func invalid(change: String, message: String) throws {
        var manifest = milo
        switch change {
        case "canvas": manifest.canvas = [32]
        case "missing": manifest.clips["sleep"] = nil
        case "frames": manifest.clips["idle"]?.frames = 0
        case "fps": manifest.clips["idle"]?.fps = 0
        case "sequence": manifest.clips["idle"]?.sequence = [0, 6]
        case "empty": manifest.clips["idle"]?.sequence = []
        case "path": manifest.clips["idle"]?.file = "../../secreto.png"
        case "laps": manifest.clips["idle"]?.laps = 0
        default: manifest.clips["walk"]?.speed = nil
        }
        let error = #expect(throws: PetManifestError.self) { try manifest.validate() }
        #expect(error?.description.hasPrefix(message) == true)
    }
}
