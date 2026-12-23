import Foundation
import Testing

/// IslandCore se prueba sin pantalla porque no depende de ningún framework de interfaz.
@Test("IslandCore no importa frameworks de interfaz")
func islandCoreStaysPure() throws {
    let target = URL(filePath: #filePath)
        .deletingLastPathComponent()
        .appending(path: "../../Sources/IslandCore")
        .standardizedFileURL
    let files = try FileManager.default.subpathsOfDirectory(atPath: target.path)
        .filter { $0.hasSuffix(".swift") }
    #expect(!files.isEmpty)

    for file in files {
        let source = try String(contentsOf: target.appending(path: file), encoding: .utf8)
        #expect(
            !source.contains(/import\s+(AppKit|Cocoa|SwiftUI|QuartzCore|SpriteKit)\b/),
            "\(file) importa un framework de interfaz"
        )
    }
}
