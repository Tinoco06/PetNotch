import AVFoundation
import os
@preconcurrency import ScreenCaptureKit

/// Graba lo que el usuario elige. Las pruebas del módulo usan uno de mentira.
struct ScreenRecorder {
    enum Event: Equatable {
        case started
        /// Ya no graba, lo haya parado quien lo haya parado. Falta que macOS cierre el vídeo.
        case stopped
        case saved(Recording)
        case failed
    }

    /// Enseña el selector de macOS y graba lo que se elija. Si se cierra sin elegir, no pasa nada.
    var record: (_ sound: RecordingSound, _ hear: @escaping (Event) -> Void) -> Void
    var stop: () -> Void

    static var system: ScreenRecorder {
        let capture = ScreenCapture()
        return ScreenRecorder(record: { capture.choose(sound: $0, hear: $1) }, stop: { capture.stop() })
    }
}

/// Habla con ScreenCaptureKit.
///
/// Lo que se graba se elige cada vez en el selector de macOS. Por eso no hace falta el permiso de grabación
/// de pantalla, que dejaría ver todo y siempre: PetNotch solo recibe lo elegido, y hasta que se para.
///
/// Graba el sistema, no la app: si PetNotch se cierra a mitad, el vídeo se guarda igual.
final class ScreenCapture: NSObject {
    /// Una grabación en marcha.
    private struct Take {
        let stream: SCStream
        let output: SCRecordingOutput
        let file: URL
        /// Mientras dura, la pantalla no se apaga sola: cortaría el vídeo.
        let awake: any NSObjectProtocol
    }

    private static let folder = URL.moviesDirectory.appending(path: "PetNotch")

    private let log = Logger(category: "recording")
    var sound = RecordingSound()
    /// A quién contarle lo que pasa.
    var hear: (ScreenRecorder.Event) -> Void = { _ in }
    private var isPickerActive = false
    private var take: Take?

    func choose(sound: RecordingSound, hear: @escaping (ScreenRecorder.Event) -> Void) {
        guard take == nil else { return }
        (self.sound, self.hear) = (sound, hear)
        let picker = SCContentSharingPicker.shared
        if !isPickerActive {
            isPickerActive = true
            var options = SCContentSharingPickerConfiguration()
            options.allowedPickerModes = [.singleDisplay, .singleWindow, .singleApplication]
            // Cambiar de ventana a mitad cambiaría la forma del vídeo.
            options.allowsChangingSelectedContent = false
            picker.defaultConfiguration = options
            picker.add(self)
            picker.isActive = true
        }
        picker.present(using: .display)
    }

    func stop() {
        guard let take else { return closePicker() }
        hear(.stopped)
        Task {
            do { try await take.stream.stopCapture() } catch { log.error("al parar: \(error.localizedDescription, privacy: .public)") }
            endSoon(take)
        }
    }

    /// Mientras no se usa, PetNotch no debe salir en el menú de compartir pantalla.
    private func closePicker() {
        guard isPickerActive else { return }
        isPickerActive = false
        SCContentSharingPicker.shared.remove(self)
        SCContentSharingPicker.shared.isActive = false
    }

    /// - Parameter folder: solo cambia en las pruebas.
    func record(_ filter: SCContentFilter, in folder: URL = ScreenCapture.folder) {
        guard take == nil else { return }
        let options = Self.options(for: filter, sound: sound), video = SCRecordingOutputConfiguration()
        // Con la voz se han visto MP4 que no se abren. Al final se pasa a uno.
        video.outputFileType = sound.voice ? .mov : .mp4
        video.outputURL = folder.appending(path: Self.fileName(at: .now)).appendingPathExtension(sound.voice ? "mov" : "mp4")
        video.videoCodecType = Self.codec(width: options.width, height: options.height)
        let take = Take(
            stream: SCStream(filter: filter, configuration: options, delegate: self),
            output: SCRecordingOutput(configuration: video, delegate: self), file: video.outputURL,
            awake: ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled], reason: "Screen recording")
        )
        self.take = take
        Task {
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try take.stream.addRecordingOutput(take.output)
                try await take.stream.startCapture()
            } catch {
                log.error("no ha empezado: \((error as NSError).domain, privacy: .public) \((error as NSError).code)")
                guard self.take?.output === take.output else { return }
                close(take)
                hear(.failed)
            }
        }
    }

    // MARK: Final

    /// macOS avisa enseguida de que ha cerrado el vídeo, salvo con el micrófono, que no lo hace. Hasta que lo
    /// cierra no se puede abrir, así que también se mira. Como mucho, cinco segundos.
    private func endSoon(_ take: Take) {
        let file = take.file, output = ObjectIdentifier(take.output)
        Task {
            for _ in 0..<50 where (try? await AVURLAsset(url: file).load(.duration)) == nil {
                try? await Task.sleep(for: .milliseconds(100))
            }
            end(output)
        }
    }

    /// Lo que cuenta es si el vídeo se puede abrir, haya acabado como haya acabado.
    private func end(_ output: ObjectIdentifier) {
        guard let take, ObjectIdentifier(take.output) == output else { return }
        close(take)
        Task {
            let file = take.file.pathExtension == "mov" ? await SoundMixer.join(take.file) : take.file
            let length = try? await AVURLAsset(url: file).load(.duration).seconds
            log.notice("grabación terminada, \(length == nil ? "sin vídeo" : "guardada", privacy: .public)")
            hear(length.map { .saved(Recording(file: file, length: .seconds($0))) } ?? .failed)
        }
    }

    private func close(_ take: Take) {
        self.take = nil
        ProcessInfo.processInfo.endActivity(take.awake)
        closePicker()
    }

    // MARK: Vídeo

    static func options(for filter: SCContentFilter, sound: RecordingSound) -> SCStreamConfiguration {
        let options = SCStreamConfiguration(), scale = CGFloat(filter.pointPixelScale)
        options.width = Int(filter.contentRect.width * scale)
        options.height = Int(filter.contentRect.height * scale)
        // Sin esto guarda los colores de la pantalla como si fueran los de un vídeo, y salen apagados.
        options.colorSpaceName = CGColorSpace.itur_709
        // Al grabar una ventana, solo ella: con su sombra saldría encogida en medio de un marco negro.
        options.ignoreShadowsSingleWindow = true
        options.captureMicrophone = sound.voice
        options.capturesAudio = sound.mac
        // Los avisos de PetNotch no son parte de lo que se graba.
        options.excludesCurrentProcessAudio = true
        return options
    }

    /// H.264 se abre en cualquier sitio, pero el chip solo lo hace hasta 4096×2304. En una pantalla 5K lo
    /// haría el procesador: un 480 % de CPU, frente al 3 % de HEVC.
    nonisolated static func codec(width: Int, height: Int) -> AVVideoCodecType {
        width <= 4096 && height <= 2304 ? .h264 : .hevc
    }

    /// "Recording 2026-12-24 13.05.33". Por orden de nombre quedan por fecha.
    static func fileName(at date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH.mm.ss"
        return String(localized: "Recording \(formatter.string(from: date))")
    }
}

/// macOS contesta desde sus propios hilos, y puede hacerlo tarde: lo de una grabación anterior no cuenta.
extension ScreenCapture: SCContentSharingPickerObserver, SCStreamDelegate, SCRecordingOutputDelegate {
    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker, didUpdateWith filter: SCContentFilter, for stream: SCStream?) {
        Task { @MainActor in if isPickerActive { record(filter) } }
    }

    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker, didCancelFor stream: SCStream?) {
        Task { @MainActor in if take == nil { closePicker() } }
    }

    nonisolated func contentSharingPickerStartDidFailWithError(_ error: any Error) {
        Task { @MainActor in
            log.error("el selector no ha salido: \(error.localizedDescription, privacy: .public)")
            closePicker()
            hear(.failed)
        }
    }

    nonisolated func recordingOutputDidStartRecording(_ output: SCRecordingOutput) {
        let output = ObjectIdentifier(output)
        Task { @MainActor in
            guard take.map({ ObjectIdentifier($0.output) }) == output else { return }
            log.notice("grabando")
            hear(.started)
        }
    }

    nonisolated func recordingOutputDidFinishRecording(_ output: SCRecordingOutput) {
        let output = ObjectIdentifier(output)
        Task { @MainActor in end(output) }
    }

    nonisolated func recordingOutput(_ output: SCRecordingOutput, didFailWithError error: any Error) {
        let output = ObjectIdentifier(output)
        Task { @MainActor in
            log.error("el vídeo ha fallado: \(error.localizedDescription, privacy: .public)")
            end(output)
        }
    }

    /// Lo ha parado el usuario desde la barra de menús, o macOS.
    nonisolated func stream(_ stream: SCStream, didStopWithError error: any Error) {
        let stream = ObjectIdentifier(stream)
        Task { @MainActor in
            guard let take, ObjectIdentifier(take.stream) == stream else { return }
            log.notice("parada desde fuera: \((error as NSError).code)")
            hear(.stopped)
            endSoon(take)
        }
    }
}
