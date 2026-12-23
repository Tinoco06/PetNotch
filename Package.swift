// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "ProjectIsland",
    platforms: [.macOS(.v26)],
    targets: [
        // Lógica pura, sin AppKit ni SwiftUI.
        .target(name: "IslandCore"),
        .target(name: "PetCore"),

        // La app. scripts/build-app.sh monta el .app y copia Resources/.
        .executableTarget(
            name: "ProjectIsland",
            dependencies: ["IslandCore", "PetCore"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),

        .testTarget(name: "IslandCoreTests", dependencies: ["IslandCore"]),
        .testTarget(name: "PetCoreTests", dependencies: ["PetCore"]),
        // Módulos, ventanas y vistas. Usa la app como biblioteca.
        .testTarget(
            name: "ProjectIslandTests",
            dependencies: ["ProjectIsland"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ]
)
