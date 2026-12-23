import AppKit
import Metal
import QuartzCore
import SwiftUI
import Testing

/// Píxeles de una imagen, o de una vista dibujada en memoria a escala 2. Permite comprobar lo
/// que se dibuja sin mirar la pantalla.
struct Raster {
    let width: Int
    let height: Int
    private let pixels: [UInt8]
    private let scale: CGFloat = 2

    init(_ view: some View, size: CGSize) throws {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        renderer.scale = 2
        try self.init(try #require(renderer.cgImage))
    }

    init(_ image: CGImage) throws {
        width = image.width
        height = image.height
        var buffer = [UInt8](repeating: 0, count: width * height * 4)
        let context = try #require(CGContext(
            data: &buffer, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        pixels = buffer
    }

    /// - Parameter pixels: RGBA, empezando por arriba.
    fileprivate init(width: Int, height: Int, pixels: [UInt8]) {
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    /// De 0 a 255, con el origen arriba a la izquierda.
    func alpha(_ x: Int, _ y: Int) -> UInt8 { pixels[(y * width + x) * 4 + 3] }
    func color(_ x: Int, _ y: Int) -> UInt32 {
        pixels[(y * width + x) * 4..<(y * width + x) * 4 + 3].reduce(0) { $0 << 8 | UInt32($1) }
    }

    /// Para mirarla cuando una prueba falla.
    func write(to path: String) throws {
        let data = try #require(CGDataProvider(data: Data(pixels) as CFData))
        let image = try #require(CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: data, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        ))
        let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
        try png.write(to: URL(filePath: path))
    }

    /// Rectángulo que contiene todo lo dibujado, en puntos. `nil` si no hay nada.
    var inkedArea: CGRect? {
        var minX = width, minY = height, maxX = -1, maxY = -1
        for y in 0..<height {
            for x in 0..<width where alpha(x, y) > 0 {
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= 0 else { return nil }
        return CGRect(
            x: CGFloat(minX) / scale, y: CGFloat(minY) / scale,
            width: CGFloat(maxX - minX + 1) / scale, height: CGFloat(maxY - minY + 1) / scale
        )
    }
}

/// El compositor real de Core Animation, dibujando en memoria a escala 2.
///
/// `CALayer.render(in:)` no sirve para esto: no hace caso del filtro de ampliación ni de las
/// animaciones.
final class Compositor {
    private let width: Int
    private let height: Int
    private let queue: any MTLCommandQueue
    private let texture: any MTLTexture
    private let renderer: CARenderer

    /// - Parameter layer: capas que no estén en ninguna ventana.
    init(_ layer: CALayer, size: CGSize) throws {
        let device = try #require(MTLCreateSystemDefaultDevice(), "Sin GPU no se puede comprobar")
        queue = try #require(device.makeCommandQueue())
        width = Int(size.width * 2)
        height = Int(size.height * 2)
        let format = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false
        )
        format.usage = [.renderTarget, .shaderRead]
        format.storageMode = .shared
        texture = try #require(device.makeTexture(descriptor: format))

        // Convierte los puntos en píxeles, como hace una ventana.
        let screen = CALayer()
        screen.anchorPoint = .zero
        screen.bounds = CGRect(x: 0, y: 0, width: width, height: height)
        layer.anchorPoint = .zero
        layer.bounds = CGRect(origin: .zero, size: size)
        layer.position = .zero
        layer.transform = CATransform3DMakeScale(2, 2, 1)
        screen.addSublayer(layer)

        renderer = CARenderer(mtlTexture: texture, options: [kCARendererMetalCommandQueue: queue])
        renderer.layer = screen
        renderer.bounds = screen.bounds
        CATransaction.flush()
    }

    /// - Parameter time: instante de las animaciones, como `CACurrentMediaTime()`.
    func picture(at time: CFTimeInterval = CACurrentMediaTime()) throws -> Raster {
        // El compositor pinta encima de lo que haya: primero se borra la imagen anterior.
        let blank = MTLRenderPassDescriptor()
        blank.colorAttachments[0].texture = texture
        blank.colorAttachments[0].loadAction = .clear
        blank.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        blank.colorAttachments[0].storeAction = .store
        let start = try #require(queue.makeCommandBuffer())
        start.makeRenderCommandEncoder(descriptor: blank)?.endEncoding()
        start.commit()

        renderer.beginFrame(atTime: time, timeStamp: nil)
        renderer.addUpdate(renderer.bounds)
        renderer.render()
        renderer.endFrame()
        let end = try #require(queue.makeCommandBuffer())
        end.commit()
        end.waitUntilCompleted()

        // Llega en BGRA y empezando por abajo.
        let row = width * 4
        var bgra = [UInt8](repeating: 0, count: row * height)
        texture.getBytes(&bgra, bytesPerRow: row, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        for i in stride(from: 0, to: bgra.count, by: 4) { bgra.swapAt(i, i + 2) }
        var pixels: [UInt8] = []
        pixels.reserveCapacity(bgra.count)
        for y in (0..<height).reversed() { pixels += bgra[y * row..<(y + 1) * row] }
        return Raster(width: width, height: height, pixels: pixels)
    }
}
