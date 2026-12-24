#!/usr/bin/env swift
// Convierte los sprites de Resources/Pets/ en las animaciones del README: docs/images/<mascota>.png
// Son PNG animados y no GIF, para que el fondo sea transparente de verdad.
//
// Uso: scripts/make-previews.swift
import AppKit
import ImageIO
import UniformTypeIdentifiers

struct Manifest: Decodable {
    struct Clip: Decodable { let file: String, frames: Int, fps: Double, sequence: [Int]? }
    let id: String, canvas: [Int], clips: [String: Clip]
}

func stop(_ reason: String) -> Never {
    FileHandle.standardError.write(Data((reason + "\n").utf8))
    exit(1)
}

/// Qué se enseña y cuántos pasos de cada clip.
let story = [("idle", 8), ("walk", 12), ("play", 16), ("react", 5), ("dance", 16), ("idle", 4), ("sleep", 8)]
let scale = 5
/// Todas en un lienzo igual, con los pies en el suelo: así se comparan sus tamaños.
let canvas = (width: 32, height: 22)

let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let output = root.appending(path: "docs/images")
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
let folders = try FileManager.default.contentsOfDirectory(at: root.appending(path: "Resources/Pets"), includingPropertiesForKeys: nil)
    .filter { FileManager.default.fileExists(atPath: $0.appending(path: "manifest.json").path) }

for folder in folders {
    let manifest = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: folder.appending(path: "manifest.json")))
    let width = manifest.canvas[0], height = manifest.canvas[1]
    let file = output.appending(path: "\(manifest.id).png")
    guard let destination = CGImageDestinationCreateWithURL(
        file as CFURL, UTType.png.identifier as CFString, story.reduce(0) { $0 + $1.1 }, nil
    ) else { stop("No se puede crear \(file.path)") }
    CGImageDestinationSetProperties(destination, [kCGImagePropertyPNGDictionary: [kCGImagePropertyAPNGLoopCount: 0]] as CFDictionary)

    for (name, steps) in story {
        guard let clip = manifest.clips[name],
              let source = CGImageSourceCreateWithURL(folder.appending(path: clip.file) as CFURL, nil),
              let sheet = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { stop("\(manifest.id): falta «\(name)»") }
        let order = clip.sequence ?? Array(0..<clip.frames)
        for step in 0..<steps {
            let frame = order[step % order.count]
            guard let sprite = sheet.cropping(to: CGRect(x: frame * width, y: 0, width: width, height: height)),
                  let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(
                      data: nil, width: canvas.width * scale, height: canvas.height * scale, bitsPerComponent: 8, bytesPerRow: 0,
                      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  )
            else { stop("\(manifest.id): no se puede dibujar «\(name)»") }
            context.interpolationQuality = .none
            context.draw(sprite, in: CGRect(
                x: (canvas.width - width) / 2 * scale, y: 0, width: width * scale, height: height * scale
            ))
            guard let image = context.makeImage() else { stop("\(manifest.id): no se puede dibujar «\(name)»") }
            CGImageDestinationAddImage(destination, image, [
                kCGImagePropertyPNGDictionary: [kCGImagePropertyAPNGDelayTime: 1 / clip.fps],
            ] as CFDictionary)
        }
    }
    guard CGImageDestinationFinalize(destination) else { stop("No se puede escribir \(file.path)") }
    print("docs/images/\(file.lastPathComponent)")
}
