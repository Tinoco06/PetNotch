import AppKit
import PetCore
@testable import ProjectIsland
import Testing

/// Las mascotas del repositorio, las mismas que se copian dentro de la app.
let petFolder = URL(filePath: #filePath).deletingLastPathComponent()
    .appending(path: "../../Resources/Pets").standardizedFileURL
let miloFolder = petFolder.appending(path: "Milo")

@Suite("Arte de las mascotas")
struct PetArtTests {
    private nonisolated static let names = ["Milo", "Coco", "Pipo"]

    private func load(_ name: String) throws -> PetSprites { try PetAssetManager.load(petFolder.appending(path: name)) }

    @Test("Se pueden elegir las tres, con Milo delante")
    func breeds() throws {
        let breeds = PetAssetManager.breeds(in: petFolder)
        #expect(breeds.map(\.name) == ["Milo", "Coco", "Pipo"])
        #expect(Set(breeds.map(\.id)).count == 3)
        for breed in breeds {
            let portrait = try #require(PetAssetManager.portrait(of: breed))
            #expect(portrait.width <= 32 && portrait.height <= 20)
        }
        #expect(PetAssetManager.breeds(in: nil).isEmpty)
    }

    @Test("Tiene los cinco clips, recortados y dentro del lienzo", arguments: names)
    func clips(name: String) throws {
        let pet = try load(name)
        #expect(Set(pet.clips.keys) == Set(PetManifest.required))
        for clip in pet.clips.values {
            #expect(CGRect(x: 0, y: 0, width: 32, height: 22).contains(clip.bounds))
            #expect(CGFloat(clip.image.height) == clip.bounds.height)
            for step in clip.steps {
                #expect(step.minX >= 0 && step.maxX <= 1)
                // Cae en píxeles exactos de la tira: si no, se vería parte del fotograma vecino.
                let x = step.minX * CGFloat(clip.image.width)
                #expect(abs(x - x.rounded()) < 0.0001)
            }
        }
    }

    @Test("Pisa el suelo y no asoma por encima de la pantalla", arguments: names)
    func fitsUnderTheScreenEdge(name: String) throws {
        for clip in try load(name).clips.values {
            #expect(clip.bounds.minY == 0)
            // Los pies van 2 pt por encima del borde del notch, así que se pierden dos filas.
            #expect(clip.bounds.maxY <= 20)
        }
    }

    @Test("Solo opaco o transparente, y 16 colores como mucho", arguments: names)
    func pixels(name: String) throws {
        var colors: Set<UInt32> = []
        for clip in try load(name).clips.values {
            let raster = try Raster(clip.image)
            for y in 0..<raster.height {
                for x in 0..<raster.width {
                    let alpha = raster.alpha(x, y)
                    #expect(alpha == 0 || alpha == 255)
                    if alpha == 255 { colors.insert(raster.color(x, y)) }
                }
            }
        }
        #expect((2...16).contains(colors.count))
    }

    @Test("Los PNG corresponden a los dibujos de Art/", arguments: names, ["idle", "walk", "play", "react", "sleep"])
    func matchesSource(name: String, clipName: String) throws {
        let source = petFolder.appending(path: "../../Art/\(name)/\(clipName).txt").standardizedFileURL
        let rows = try String(contentsOf: source, encoding: .utf8).split(separator: "\n").filter { !$0.hasPrefix("#") }
        let clip = try #require(try load(name).manifest.clips[clipName])
        #expect(rows.count == clip.frames * 22)

        let image = try #require(NSImage(contentsOf: petFolder.appending(path: "\(name)/\(clip.file)")))
        let raster = try Raster(try #require(image.cgImage(forProposedRect: nil, context: nil, hints: nil)))
        for (i, row) in rows.enumerated() {
            for (x, letter) in row.enumerated() {
                #expect((letter == ".") == (raster.alpha(i / 22 * 32 + x, i % 22) == 0))
            }
        }
    }
}

@Suite("Arte defectuoso")
struct BrokenArtTests {
    /// Copia de Milo en una carpeta temporal, para estropearla.
    private func broken(_ change: (URL) throws -> Void) throws -> String {
        let folder = FileManager.default.temporaryDirectory.appending(path: "milo-\(UUID().uuidString)")
        try FileManager.default.copyItem(at: miloFolder, to: folder)
        defer { try? FileManager.default.removeItem(at: folder) }
        try change(folder)
        let error = #expect(throws: (any Error).self) { try PetAssetManager.load(folder) }
        return error.map { "\($0)" } ?? ""
    }

    private func edit(_ folder: URL, _ old: String, _ new: String) throws {
        let file = folder.appending(path: "manifest.json")
        let text = try String(contentsOf: file, encoding: .utf8)
        #expect(text.contains(old))
        try text.replacingOccurrences(of: old, with: new).write(to: file, atomically: true, encoding: .utf8)
    }

    @Test("Explica qué falta o qué no cuadra")
    func messages() throws {
        #expect(try broken { try FileManager.default.removeItem(at: $0.appending(path: "manifest.json")) } == "manifest.json is missing.")
        #expect(try broken { try edit($0, "\"id\"", "id") } == "manifest.json doesn’t have the expected format.")
        #expect(try broken { try edit($0, "\"sleep\": {", "\"nap\": {") } == "The “sleep” clip is missing.")
        #expect(try broken { try FileManager.default.removeItem(at: $0.appending(path: "walk.png")) } == "walk.png is missing or isn’t an image.")
        #expect(try broken { try Data("no".utf8).write(to: $0.appending(path: "walk.png")) } == "walk.png is missing or isn’t an image.")
        #expect(try broken { try edit($0, "\"react.png\", \"frames\": 5", "\"react.png\", \"frames\": 4") } == "react.png is 160×22 and should be 128×22.")
        #expect(try broken { try edit($0, "\"walk.png\"", "\"../Milo/walk.png\"") }.contains("invalid file name"))
    }
}
