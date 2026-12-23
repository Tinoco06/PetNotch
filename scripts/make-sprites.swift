#!/usr/bin/env swift
// Convierte los dibujos de Art/<mascota>/ en las tiras PNG de Resources/Pets/<mascota>/.
// Solo hace falta al cambiar un dibujo: los PNG están en el repositorio. Si el arte viene ya en
// PNG, basta con sustituir esos archivos y ajustar manifest.json.
//
// Uso: scripts/make-sprites.swift [mascota]   (por defecto, Milo)
//
// Cada .txt es una animación: fotogramas de texto separados por una línea vacía, con una letra
// por píxel. Los colores están en palette.txt y el punto es transparente.
import AppKit
import ImageIO
import UniformTypeIdentifiers

func stop(_ reason: String) -> Never {
    FileHandle.standardError.write(Data((reason + "\n").utf8))
    exit(1)
}

/// Líneas sin comentarios.
func lines(of file: URL) throws -> [String] {
    try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n").filter { !$0.hasPrefix("#") }
}

let pet = CommandLine.arguments.dropFirst().first ?? "Milo"
let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let art = root.appending(path: "Art/\(pet)"), output = root.appending(path: "Resources/Pets/\(pet)")

var palette: [Character: [UInt8]] = [".": [0, 0, 0, 0]]
for line in try lines(of: art.appending(path: "palette.txt")) where !line.isEmpty {
    let fields = line.split(separator: " ")
    guard fields.count >= 2, let letter = fields[0].first, let rgb = UInt32(fields[1], radix: 16) else {
        stop("palette.txt: no entiendo «\(line)»")
    }
    palette[letter] = [UInt8(rgb >> 16 & 0xFF), UInt8(rgb >> 8 & 0xFF), UInt8(rgb & 0xFF), 255]
}

try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
let clips = try FileManager.default.contentsOfDirectory(at: art, includingPropertiesForKeys: nil)
    .filter { $0.pathExtension == "txt" && $0.lastPathComponent != "palette.txt" }
    .sorted { $0.path < $1.path }

for clip in clips {
    let name = clip.deletingPathExtension().lastPathComponent
    let frames = try lines(of: clip).split(separator: "").map { $0.map(Array.init) }
    guard let first = frames.first, let width = first.first?.count else { stop("\(name): está vacío") }
    let height = first.count

    var pixels = [UInt8](repeating: 0, count: width * frames.count * height * 4)
    for (i, frame) in frames.enumerated() {
        guard frame.count == height, frame.allSatisfy({ $0.count == width }) else {
            stop("\(name): el fotograma \(i) no mide \(width)×\(height)")
        }
        for (y, row) in frame.enumerated() {
            for (x, letter) in row.enumerated() {
                guard let color = palette[letter] else { stop("\(name): «\(letter)» no está en palette.txt") }
                let offset = (y * width * frames.count + i * width + x) * 4
                pixels.replaceSubrange(offset..<offset + 4, with: color)
            }
        }
    }

    let file = output.appending(path: "\(name).png")
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
          let provider = CGDataProvider(data: Data(pixels) as CFData),
          let image = CGImage(
              width: width * frames.count, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
              bytesPerRow: width * frames.count * 4, space: space,
              bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
              provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
          ),
          let destination = CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { stop("\(name): no se puede crear \(file.path)") }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { stop("\(name): no se puede escribir \(file.path)") }
    print("\(file.lastPathComponent): \(frames.count) fotogramas de \(width)×\(height)")
}
