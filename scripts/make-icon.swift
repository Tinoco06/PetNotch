#!/usr/bin/env swift
// Dibuja el icono de la app: Milo sentado bajo el notch. Sale de su propio sprite, así que si cambia
// el dibujo basta con repetirlo. Escribe Resources/AppIcon.icns.
//
// Uso: scripts/make-icon.swift [carpeta donde dejar también los PNG]
import AppKit
import ImageIO
import UniformTypeIdentifiers

func stop(_ reason: String) -> Never {
    FileHandle.standardError.write(Data((reason + "\n").utf8))
    exit(1)
}

let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let sheetFile = root.appending(path: "Resources/Pets/Milo/idle.png")
let frame = CGRect(x: 0, y: 0, width: 32, height: 22)
guard let source = CGImageSourceCreateWithURL(sheetFile as CFURL, nil),
      let sprite = CGImageSourceCreateImageAtIndex(source, 0, nil)?.cropping(to: frame),
      let space = CGColorSpace(name: CGColorSpace.sRGB)
else { stop("No se puede leer \(sheetFile.path)") }

func color(_ hex: Int) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
}

/// Lo que ocupa Milo dentro de su lienzo, medido desde arriba.
let ink: CGRect = {
    var pixels = [UInt8](repeating: 0, count: 32 * 22 * 4)
    pixels.withUnsafeMutableBytes { bytes in
        CGContext(
            data: bytes.baseAddress, width: 32, height: 22, bitsPerComponent: 8, bytesPerRow: 32 * 4,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )?.draw(sprite, in: frame)
    }
    let inked = (0..<32 * 22).filter { pixels[$0 * 4 + 3] > 0 }
    guard let left = inked.map({ $0 % 32 }).min(), let right = inked.map({ $0 % 32 }).max(),
          let top = inked.map({ $0 / 32 }).min(), let bottom = inked.map({ $0 / 32 }).max()
    else { stop("El dibujo de Milo está vacío") }
    return CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1)
}()

/// La cara, para los tamaños en los que el cuerpo entero sería una mancha.
let face: CGImage = {
    let area = CGRect(x: 13, y: 2, width: 14, height: 13)
    guard let context = CGContext(
        data: nil, width: 14, height: 13, bitsPerComponent: 8, bytesPerRow: 0,
        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ), let head = sprite.cropping(to: area) else { stop("No se puede recortar la cara de Milo") }
    context.draw(head, in: CGRect(x: 0, y: 0, width: 14, height: 13))
    // El trozo de lomo que queda bajo la barbilla.
    context.clear(CGRect(x: 0, y: 0, width: 1, height: 2))
    context.clear(CGRect(x: 1, y: 0, width: 1, height: 1))
    guard let image = context.makeImage() else { stop("No se puede recortar la cara de Milo") }
    return image
}()

/// A 16 y 32 píxeles: sin margen, con la cara y el notch cuadrados con los píxeles.
func smallIcon(side: Int) -> CGImage {
    guard let context = CGContext(
        data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { stop("No se puede dibujar a \(side) píxeles") }
    context.scaleBy(x: CGFloat(side) / 16, y: CGFloat(side) / 16)
    context.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: 16, height: 16), cornerWidth: 3.6, cornerHeight: 3.6, transform: nil))
    context.clip()
    context.setFillColor(color(0x56B5B3))
    context.fill(CGRect(x: 0, y: 0, width: 16, height: 16))
    context.setFillColor(color(0x000000))
    context.fill(CGRect(x: 5, y: 14, width: 6, height: 2))
    context.interpolationQuality = .none
    context.draw(face, in: CGRect(x: 1, y: 1, width: 14, height: 13))
    guard let image = context.makeImage() else { stop("No se puede dibujar a \(side) píxeles") }
    return image
}

/// - Parameter side: en píxeles. Las medidas son las de un icono de 1024 con el margen de macOS.
func icon(side: Int) -> CGImage {
    if side <= 32 { return smallIcon(side: side) }
    guard let context = CGContext(
        data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { stop("No se puede dibujar a \(side) píxeles") }
    let unit = CGFloat(side) / 1024
    context.scaleBy(x: unit, y: unit)

    let plate = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = CGPath(roundedRect: plate, cornerWidth: 186, cornerHeight: 186, transform: nil)
    context.addPath(shape)
    context.clip()
    // El turquesa de la pelota de Milo, que resalta su naranja.
    guard let gradient = CGGradient(colorsSpace: space, colors: [color(0x7FDDD3), color(0x2C8C93)] as CFArray, locations: [0, 1])
    else { stop("No se puede crear el fondo") }
    context.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])

    // El notch, con las curvas de arriba de la isla.
    let notch = CGRect(x: 322, y: 804, width: 380, height: 120), radius: CGFloat = 48, flare: CGFloat = 28
    let path = CGMutablePath()
    path.move(to: CGPoint(x: notch.minX - flare, y: notch.maxY))
    path.addQuadCurve(to: CGPoint(x: notch.minX, y: notch.maxY - flare), control: CGPoint(x: notch.minX, y: notch.maxY))
    path.addArc(tangent1End: CGPoint(x: notch.minX, y: notch.minY), tangent2End: CGPoint(x: notch.maxX, y: notch.minY), radius: radius)
    path.addArc(tangent1End: CGPoint(x: notch.maxX, y: notch.minY), tangent2End: CGPoint(x: notch.maxX, y: notch.maxY), radius: radius)
    path.addLine(to: CGPoint(x: notch.maxX, y: notch.maxY - flare))
    path.addQuadCurve(to: CGPoint(x: notch.maxX + flare, y: notch.maxY), control: CGPoint(x: notch.maxX, y: notch.maxY))
    path.closeSubpath()
    context.addPath(path)
    context.setFillColor(color(0x000000))
    context.fillPath()

    // Cada píxel de Milo es un cuadrado exacto en el icono grande. En los pequeños se suaviza.
    let pixel: CGFloat = 28
    let size = CGSize(width: ink.width * pixel, height: ink.height * pixel)
    let origin = CGPoint(x: (512 - size.width / 2).rounded(), y: 168)
    context.setFillColor(color(0x1F6A72).copy(alpha: 0.45) ?? color(0x1F6A72))
    context.fillEllipse(in: CGRect(x: origin.x + 40, y: origin.y - 26, width: size.width - 80, height: 56))

    guard let milo = sprite.cropping(to: ink) else { stop("No se puede recortar a Milo") }
    context.interpolationQuality = .none
    if side < 1024, let big = enlarged(milo, by: Int(pixel)) {
        context.interpolationQuality = .high
        context.draw(big, in: CGRect(origin: origin, size: size))
    } else {
        context.draw(milo, in: CGRect(origin: origin, size: size))
    }
    guard let image = context.makeImage() else { stop("No se puede dibujar a \(side) píxeles") }
    return image
}

func enlarged(_ image: CGImage, by scale: Int) -> CGImage? {
    let context = CGContext(
        data: nil, width: image.width * scale, height: image.height * scale, bitsPerComponent: 8, bytesPerRow: 0,
        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )
    context?.interpolationQuality = .none
    context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width * scale, height: image.height * scale))
    return context?.makeImage()
}

func write(_ image: CGImage, to file: URL) {
    guard let destination = CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { stop("No se puede crear \(file.path)") }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { stop("No se puede escribir \(file.path)") }
}

let temporary = FileManager.default.temporaryDirectory.appending(path: "petnotch-icon-\(getpid())")
defer { try? FileManager.default.removeItem(at: temporary) }
let iconset = temporary.appending(path: "AppIcon.iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    write(icon(side: points), to: iconset.appending(path: "icon_\(points)x\(points).png"))
    write(icon(side: points * 2), to: iconset.appending(path: "icon_\(points)x\(points)@2x.png"))
}
if CommandLine.arguments.count > 1 {
    let folder = URL(filePath: CommandLine.arguments[1])
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    for side in [16, 32, 64, 128, 1024] { write(icon(side: side), to: folder.appending(path: "icon-\(side).png")) }
}

let iconutil = Process()
iconutil.executableURL = URL(filePath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", root.appending(path: "Resources/AppIcon.icns").path]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else { stop("iconutil no ha podido crear el icono") }
print("Resources/AppIcon.icns")
