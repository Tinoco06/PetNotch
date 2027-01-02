import AppKit
import PetCore

/// El arte de una mascota, listo para dibujar.
struct PetSprites {
    struct Clip {
        /// La tira de fotogramas, sin las filas vacías.
        let image: CGImage
        /// Lo que ocupa en el lienzo, en píxeles de arte y con el origen abajo a la izquierda.
        /// Es igual en todos los fotogramas y va recortado: el margen también capturaría clics.
        let bounds: CGRect
        /// Trozo de la tira que se ve en cada paso, de 0 a 1.
        let steps: [CGRect]
        /// Segundos que tarda en verse una vez.
        let duration: TimeInterval
        let loops: Bool
        /// Vueltas antes de quedarse quieto. `nil`: no para.
        let laps: Int?
        /// `false` si no se debe reflejar al mirar a la izquierda.
        let mirrors: Bool
        /// Píxeles de arte por segundo a los que los pies no resbalan.
        let speed: Double?

        /// Lo que avanza el cuerpo con cada fotograma. Es un píxel si el dibujo no anda.
        var stride: Double { speed.map { $0 * duration / Double(steps.count) } ?? 1 }
    }

    let manifest: PetManifest
    let clips: [PetState: Clip]
}

/// Una mascota que se puede elegir.
struct PetBreed: Equatable, Identifiable {
    let id: String
    let name: String
    let folder: URL
}

/// Carga y comprueba el arte. Para cambiarlo basta con sustituir los archivos de la carpeta, y para
/// añadir una mascota, con añadir la suya.
enum PetAssetManager {
    // Bundle.main y no Bundle.module: ver la sección 14 de la investigación.
    static var bundled: URL? { Bundle.main.resourceURL?.appending(path: "Pets") }

    /// Las que hay en una carpeta, con Milo, la de siempre, delante. Solo lee sus nombres.
    static func breeds(in folder: URL?) -> [PetBreed] {
        struct Name: Decodable { let id, name: String }
        let folders = folder.flatMap { try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil) }
        return (folders ?? []).compactMap { folder in
            guard let data = try? Data(contentsOf: folder.appending(path: "manifest.json")),
                  let name = try? JSONDecoder().decode(Name.self, from: data)
            else { return nil }
            return PetBreed(id: name.id, name: name.name, folder: folder)
        }
        .sorted { ($0.id == "milo" ? "" : $0.name) < ($1.id == "milo" ? "" : $1.name) }
    }

    /// Un fotograma de cuerpo entero, para enseñarla sin ponerla en marcha.
    static func portrait(of breed: PetBreed) -> CGImage? {
        guard let clip = try? load(breed.folder).clips[.idle], let step = clip.steps.first else { return nil }
        let width = CGFloat(clip.image.width)
        return clip.image.cropping(to: CGRect(
            x: (step.minX * width).rounded(), y: 0, width: clip.bounds.width, height: clip.bounds.height
        ))
    }

    static func load(_ folder: URL) throws -> PetSprites {
        guard let data = try? Data(contentsOf: folder.appending(path: "manifest.json")) else {
            throw PetManifestError(String(localized: "manifest.json is missing."))
        }
        guard let manifest = try? JSONDecoder().decode(PetManifest.self, from: data) else {
            throw PetManifestError(String(localized: "manifest.json doesn’t have the expected format."))
        }
        try manifest.validate()

        var clips: [PetState: PetSprites.Clip] = [:]
        for state in PetState.allCases {
            guard let clip = manifest[state] else { continue }
            clips[state] = try load(clip, from: folder, manifest: manifest)
        }
        return PetSprites(manifest: manifest, clips: clips)
    }

    private static func load(
        _ clip: PetManifest.Clip, from folder: URL, manifest: PetManifest
    ) throws -> PetSprites.Clip {
        let url = folder.appending(path: clip.file)
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let file = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { throw PetManifestError(String(localized: "\(clip.file) is missing or isn’t an image.")) }

        let width = manifest.width, height = manifest.height
        guard file.width == width * clip.frames, file.height == height else {
            throw PetManifestError(
                String(localized: "\(clip.file) is \(file.width)×\(file.height) and should be \(width * clip.frames)×\(height).")
            )
        }
        guard let (sheet, inked) = inspect(file, frameWidth: width, frames: Set(clip.order)) else {
            throw PetManifestError(String(localized: "\(clip.file) is empty."))
        }
        // En horizontal elige `steps`; en vertical se recorta ya, para no depender de hacia dónde
        // cuenta cada API.
        let rows = CGRect(x: 0, y: inked.minY, width: CGFloat(sheet.width), height: inked.height)
        guard let strip = sheet.cropping(to: rows) else {
            throw PetManifestError(String(localized: "\(clip.file) can’t be cropped."))
        }
        return PetSprites.Clip(
            image: strip,
            bounds: CGRect(x: inked.minX, y: CGFloat(height) - inked.maxY, width: inked.width, height: inked.height),
            steps: clip.order.map { frame in
                CGRect(
                    x: (CGFloat(frame * width) + inked.minX) / CGFloat(sheet.width), y: 0,
                    width: inked.width / CGFloat(sheet.width), height: 1
                )
            },
            duration: clip.duration / Duration.seconds(1),
            loops: clip.loop,
            laps: clip.laps,
            mirrors: clip.mirrors ?? true,
            speed: clip.speed
        )
    }

    /// Descodifica la tira una sola vez y busca qué parte del lienzo usan sus fotogramas.
    /// - Returns: la imagen, y el recorte en píxeles de arte con el origen arriba a la izquierda.
    private static func inspect(_ image: CGImage, frameWidth: Int, frames: Set<Int>) -> (CGImage, CGRect)? {
        guard let context = CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let data = context.data, let decoded = context.makeImage() else { return nil }
        let pixels = data.assumingMemoryBound(to: UInt8.self)

        var minX = Int.max, minY = Int.max, maxX = -1, maxY = -1
        for y in 0..<image.height {
            for x in 0..<image.width where pixels[(y * image.width + x) * 4 + 3] > 0 && frames.contains(x / frameWidth) {
                minX = min(minX, x % frameWidth); maxX = max(maxX, x % frameWidth)
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= 0 else { return nil }
        return (decoded, CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1))
    }
}
