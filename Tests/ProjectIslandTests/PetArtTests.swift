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
    private nonisolated static let names = ["Milo", "Coco", "Nori", "Pipo", "Tango"]

    private func load(_ name: String) throws -> PetSprites { try PetAssetManager.load(petFolder.appending(path: name)) }

    @Test("Se pueden elegir las cinco, con Milo delante")
    func breeds() throws {
        let breeds = PetAssetManager.breeds(in: petFolder)
        #expect(breeds.map(\.name) == Self.names)
        #expect(Set(breeds.map(\.id)).count == 5)
        for breed in breeds {
            let portrait = try #require(PetAssetManager.portrait(of: breed))
            #expect(portrait.width <= 32 && portrait.height <= 20)
        }
        #expect(PetAssetManager.breeds(in: nil).isEmpty)
    }

    @Test("Tiene los cinco clips, recortados y dentro del lienzo", arguments: names)
    func clips(name: String) throws {
        let pet = try load(name)
        #expect(Set(pet.clips.keys).isSuperset(of: PetManifest.required + [.dance]))
        for clip in pet.clips.values {
            #expect(CGRect(x: 0, y: 0, width: pet.manifest.width, height: pet.manifest.height).contains(clip.bounds))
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
        let pet = try load(name)
        let stage = PetStage(geometry: try farAway(), manifest: pet.manifest, renderPixels: nil)
        for clip in pet.clips.values {
            #expect(clip.bounds.minY == 0)
            // Los pies van 2 pt por encima del borde del notch, así que no cabe el lienzo entero. Al saltar
            // puede perder parte de una fila, que no se nota.
            #expect(clip.bounds.maxY * stage.pixel < stage.window.height - stage.origin.y + stage.pixel)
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

    @Test("Los PNG corresponden a los dibujos de Art/", arguments: names)
    func matchesSource(name: String) throws {
        let folder = petFolder.appending(path: "../../Art/\(name)").standardizedFileURL
        let drawings = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".txt") && $0 != "palette.txt" }
        #expect(drawings.count >= 5)
        for drawing in drawings { try compare(name, clip: String(drawing.dropLast(4)), with: folder.appending(path: drawing)) }
    }

    private func compare(_ name: String, clip clipName: String, with source: URL) throws {
        let rows = try String(contentsOf: source, encoding: .utf8).split(separator: "\n").filter { !$0.hasPrefix("#") }
        let manifest = try load(name).manifest
        let clip = try #require(manifest.clips[clipName]), width = manifest.width, height = manifest.height
        #expect(rows.count == clip.frames * height)

        let image = try #require(NSImage(contentsOf: petFolder.appending(path: "\(name)/\(clip.file)")))
        let raster = try Raster(try #require(image.cgImage(forProposedRect: nil, context: nil, hints: nil)))
        for (i, row) in rows.enumerated() {
            for (x, letter) in row.enumerated() {
                #expect((letter == ".") == (raster.alpha(i / height * width + x, i % height) == 0), "\(name)/\(clipName)")
            }
        }
    }
}

/// Mac y Windows enseñan las mismas mascotas: un cambio en una carpeta debe llegar a la otra.
@Suite("Mascotas compartidas con Windows")
struct SharedPetTests {
    private let windows = petFolder.appending(path: "../../windows/assets/pets").standardizedFileURL

    private func pixels(_ file: URL) throws -> [UInt32] {
        let source = try #require(CGImageSourceCreateWithURL(file as CFURL, nil), "\(file.path)")
        let raster = try Raster(try #require(CGImageSourceCreateImageAtIndex(source, 0, nil)))
        return [UInt32(raster.width)] + (0..<raster.height).flatMap { y in
            (0..<raster.width).map { raster.alpha($0, y) == 0 ? .max : raster.color($0, y) }
        }
    }

    /// El baile, de momento, solo está aquí.
    @Test("Los mismos dibujos, píxel a píxel, y al mismo ritmo")
    func same() throws {
        let breeds = PetAssetManager.breeds(in: petFolder)
        #expect(Set(PetAssetManager.breeds(in: windows).map(\.id)) == Set(breeds.map(\.id)))
        for breed in breeds {
            let here = try PetAssetManager.load(breed.folder).manifest
            let there = try PetAssetManager.load(windows.appending(path: breed.id)).manifest
            #expect(here.name == there.name && here.canvas == there.canvas)
            #expect(here.clips.filter { $0.key != "dance" } == there.clips)
            for clip in there.clips.values {
                #expect(try pixels(breed.folder.appending(path: clip.file)) == pixels(windows.appending(path: "\(breed.id)/\(clip.file)")), "\(breed.id)/\(clip.file)")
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
