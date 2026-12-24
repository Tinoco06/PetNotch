import AppKit
import IslandCore
@testable import ProjectIsland
import SwiftUI
import Testing

/// Dibuja las imágenes del README con las vistas de la app. No es una prueba: solo se ejecuta con
/// `README_IMAGES=1 ./scripts/test.sh --filter readmeImages`
@Test("Imágenes del README", .enabled(if: ProcessInfo.processInfo.environment["README_IMAGES"] != nil))
func readmeImages() throws {
    let folder = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../docs/images").standardizedFileURL
    let battery = BatteryModel(), timer = TimerModel(), tasks = TasksModel()
    battery.reading = BatteryReading(percent: 78, isPluggedIn: false, isCharging: false, minutesLeft: 380)
    timer.countdown.start(for: .seconds(1453), at: .now)
    let notice = try #require(TaskNotice(kind: .done, name: "my-app", app: "a"))
    tasks.inbox.add(notice, at: .now)
    let wing = CompactView { TimerIcon(model: timer) } trailing: { TimerWing(model: timer, isDone: false) }

    func save(_ name: String, width: CGFloat = 370, height: CGFloat, _ model: IslandModel, pet: (id: String, clip: String, frame: Int, x: CGFloat)? = nil) throws {
        let sprite = try pet.map { try petFrame($0.id, clip: $0.clip, frame: $0.frame) }
        let scene = Scene(model: model, width: width, height: height, pet: sprite, petX: pet?.x ?? 0)
        let renderer = ImageRenderer(content: scene)
        renderer.scale = 3
        let image = try #require(renderer.cgImage)
        let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
        try png.write(to: folder.appending(path: name))
    }

    try save("notch.png", width: 480, height: 72, model(.compact, .compact(id: "t", wing), wings: true), pet: ("milo", "idle", 0, 420))
    try save("battery.png", height: 84, model(.peek, .peek([.init(id: "b", view: AnyView(BatteryGlance(model: battery)))], compact: nil)))
    let line = CompactView(tint: notice.kind.color) { TaskLine(notice: notice) }
    try save("alert.png", height: 84, model(.compact, .compact(id: "n", line), hasLine: true), pet: ("coco", "play", 2, 389))
    try save("panel.png", width: 420, height: 240, model(.expanded, .expanded([
        .init(id: "a", view: AnyView(TasksPanel(model: tasks))), .init(id: "b", view: AnyView(BatteryPanel(model: battery))),
        .init(id: "t", view: AnyView(TimerPanel(model: timer))),
    ])))
}

private func model(
    _ phase: IslandState.Phase, _ content: IslandModel.Content, wings: Bool = false, hasLine: Bool = false
) -> IslandModel {
    let model = IslandModel()
    model.notch = CGRect(x: 148, y: 0, width: 184, height: 33)
    model.phase = phase
    model.content = content
    var metrics = DesignTokens.island
    if case .expanded(let cards) = content { metrics.expandedSize.height = DesignTokens.expandedHeight(cards: cards.count) }
    model.layout = IslandLayout(
        phase: phase, notch: model.notch,
        wings: wings ? IslandWings(leading: DesignTokens.leadingWing, trailing: DesignTokens.trailingWing) : .none,
        hasLine: hasLine, trailingGap: 264, metrics: metrics
    )
    return model
}

private func petFrame(_ id: String, clip: String, frame: Int) throws -> CGImage {
    let breed = try #require(PetAssetManager.breeds(in: petFolder).first { $0.id == id })
    let source = try #require(CGImageSourceCreateWithURL(breed.folder.appending(path: "\(clip).png") as CFURL, nil))
    let sheet = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    return try #require(sheet.cropping(to: CGRect(x: frame * 32, y: 0, width: 32, height: 22)))
}

/// Un trozo de pantalla: fondo, barra de menús, mascota e isla.
private struct Scene: View {
    let model: IslandModel
    let width: CGFloat
    let height: CGFloat
    let pet: CGImage?
    let petX: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(
                colors: [Color(red: 0.36, green: 0.42, blue: 0.86), Color(red: 0.55, green: 0.40, blue: 0.80), Color(red: 0.95, green: 0.60, blue: 0.55)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            Color.white.opacity(0.18).frame(height: 34)
            if let pet {
                Image(decorative: pet, scale: 1).interpolation(.none).resizable()
                    .frame(width: 48, height: 33)
                    .offset(x: petX - 24, y: -2)
            }
            IslandView(model: model, showsGuides: false)
        }
        .frame(width: DesignTokens.panelSize.width, height: height)
        // Recortada alrededor del notch, que está en el centro.
        .frame(width: width)
        .clipShape(.rect(cornerRadius: 10))
    }
}
