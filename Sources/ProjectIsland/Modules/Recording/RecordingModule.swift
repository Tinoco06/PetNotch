import AppKit
import IslandCore
import os
import SwiftUI

/// Graba la pantalla, una ventana o una app. Mientras graba, el tiempo se ve en el notch.
final class RecordingModule: IslandModule {
    static let descriptor = ModuleDescriptor(
        id: "recording", name: String(localized: "Screen recording"),
        note: String(localized: "You choose what to record each time. Videos stay on this Mac, in Movies › PetNotch.")
    )
    private static let running = "recording.running", result = "recording.result", sound = "recording.sound"

    let model = RecordingModel()

    private let log = Logger(category: "recording")
    private let context: ModuleContext
    private let recorder: ScreenRecorder
    private let microphone: Microphone

    convenience init(context: ModuleContext) { self.init(context: context, recorder: .system, microphone: .system) }

    init(context: ModuleContext, recorder: ScreenRecorder, microphone: Microphone) {
        self.context = context
        self.recorder = recorder
        self.microphone = microphone
    }

    func start() {
        model.sound = context.storage.value(RecordingSound.self, for: Self.sound) ?? RecordingSound()
        model.press = { [weak self] in self?.toggle() }
        model.setMacSound = { [weak self] isOn in self?.change { $0.mac = isOn } }
        model.setVoice = { [weak self] in self?.setVoice($0) }
    }

    func stop() {
        // macOS guarda el vídeo aunque la app se esté cerrando.
        recorder.stop()
        context.tellPet(.quietTime(false, by: Self.descriptor.id))
    }

    /// Lo que hacen el botón y el atajo: empezar o parar.
    func toggle() {
        switch model.session.state {
        case .idle where model.sound.voice:
            // Tras una actualización macOS olvida el permiso. Mejor saberlo ahora que después de narrarlo entero.
            Task { if await isVoiceAllowed() { record() } else { change { $0.voice = false } } }
        case .idle: record()
        case .recording: recorder.stop()
        case .saving: break
        }
    }

    private func record() {
        // El panel no debe salir en el vídeo.
        context.closePanel()
        recorder.record(model.sound) { [weak self] in self?.hear($0) }
    }

    // MARK: Sonido

    private func change(_ change: (inout RecordingSound) -> Void) {
        change(&model.sound)
        context.storage.save(model.sound, for: Self.sound)
    }

    private func setVoice(_ isOn: Bool) {
        guard isOn else { return change { $0.voice = false } }
        Task { if await isVoiceAllowed() { change { $0.voice = true } } }
    }

    private func isVoiceAllowed() async -> Bool {
        let answer = await microphone.ask()
        if answer == .blocked { microphone.openSettings() }
        return answer == .allowed
    }

    /// También lo usa la demo, para enseñar una grabación sin grabar.
    func hear(_ event: ScreenRecorder.Event) {
        model.session.hear(event, at: .now)
        let module = Self.descriptor.id
        switch event {
        case .started:
            context.end(Self.result)
            context.post(Activity(id: Self.running, module: module, priority: .ongoing, duration: nil))
            context.tellPet(.quietTime(true, by: module))
        case .stopped: break
        case .saved, .failed:
            // En este orden: al revés, la isla se cerraría un instante entre uno y otro.
            context.post(Activity(
                id: Self.result, module: module, priority: model.session.hasFailed ? .critical : .transient, duration: .seconds(6)
            ))
            context.end(Self.running)
            context.tellPet(.quietTime(false, by: module))
        }
    }

    func compactView(for activity: Activity) -> CompactView {
        guard activity.id == Self.result else {
            return CompactView { RecordingIcon() } trailing: { RecordingWing(session: model.session) }
        }
        return CompactView(tint: model.session.hasFailed ? .red : .green) { RecordingLine(session: model.session) }
    }

    var panel: AnyView? { AnyView(RecordingPanel(model: model)) }
}

@Observable
final class RecordingModel {
    var session = RecordingSession()
    var sound = RecordingSound()

    /// Los pone el módulo.
    @ObservationIgnored var press: () -> Void = {}
    @ObservationIgnored var setMacSound: (Bool) -> Void = { _ in }
    @ObservationIgnored var setVoice: (Bool) -> Void = { _ in }

    /// Enseña el vídeo en el Finder o, si ya no está ahí, su carpeta. Solo cambia en las pruebas.
    @ObservationIgnored var reveal: (URL) -> Void = { file in
        if FileManager.default.fileExists(atPath: file.path) {
            NSWorkspace.shared.activateFileViewerSelecting([file])
        } else {
            NSWorkspace.shared.open(file.deletingLastPathComponent())
        }
    }
}
