import IslandCore
import SwiftUI

/// Enseña los cambios de volumen y permite ajustarlo desde el panel.
final class VolumeModule: IslandModule {
    static let descriptor = ModuleDescriptor(id: "volume", name: String(localized: "Volume"))

    private let context: ModuleContext
    private let model = VolumeModel()
    private lazy var monitor = VolumeMonitor { [weak self] in self?.volumeChanged($0) }

    init(context: ModuleContext) {
        self.context = context
    }

    func start() throws {
        model.setLevel = { [weak self] in self?.monitor.setLevel($0) }
        model.setMuted = { [weak self] in self?.monitor.setMuted($0) }
        try monitor.start()
        refresh()
    }

    func stop() {
        monitor.stop()
    }

    private func volumeChanged(_ change: VolumeMonitor.Change) {
        refresh()
        switch change {
        case .level where model.reading != nil:
            context.post(Activity(
                id: Self.descriptor.id, module: Self.descriptor.id, priority: .transient, duration: .milliseconds(1500)
            ))
        case .level, .device:
            // Lo que estuviera a la vista era de la salida anterior.
            context.end(Self.descriptor.id)
        }
    }

    private func refresh() {
        model.reading = monitor.reading
        model.device = monitor.deviceName
    }

    #if DEBUG || MEASURE
    /// Enseña un cambio sin tocar el volumen real.
    func simulate(_ reading: VolumeReading) {
        model.reading = reading
        context.post(Activity(id: "volume", module: "volume", priority: .transient, duration: .milliseconds(1500)))
    }
    #endif

    func compactView(for activity: Activity) -> CompactView {
        CompactView {
            VolumeIcon(model: model)
        } trailing: {
            VolumeBar(model: model)
        }
    }

    var glance: AnyView? { model.reading == nil ? nil : AnyView(VolumeGlance(model: model)) }
    var panel: AnyView? { AnyView(VolumePanel(model: model)) }
}

@Observable
final class VolumeModel {
    /// `nil` si la salida no tiene volumen.
    var reading: VolumeReading?
    var device = ""

    @ObservationIgnored var setLevel: (Double) -> Void = { _ in }
    @ObservationIgnored var setMuted: (Bool) -> Void = { _ in }
}
