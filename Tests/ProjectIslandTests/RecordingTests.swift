import AppKit
import AVFoundation
import IslandCore
@testable import ProjectIsland
@preconcurrency import ScreenCaptureKit
import SwiftUI
import Testing

private let video = Recording(file: URL(filePath: "/tmp/a.mp4"), length: .seconds(42))

@Suite("Módulo de grabar")
final class RecordingModuleTests {
    private var log: [String] = []
    private var stored: [String: Data] = [:]
    private var hear: (ScreenRecorder.Event) -> Void = { _ in }
    private var answer = Microphone.Answer.allowed

    private func makeModule() -> RecordingModule {
        let module = RecordingModule(
            context: ModuleContext(
                post: { [weak self] in self?.log.append("post \($0.id) \($0.priority)") }, end: { [weak self] in self?.log.append("end \($0)") },
                tellPet: { [weak self] in self?.log.append("\($0)") }, closePanel: { [weak self] in self?.log.append("cierra el panel") },
                storage: ModuleStorage(load: { [weak self] in self?.stored[$0] }, save: { [weak self] in self?.stored[$0] = $1 })
            ),
            recorder: ScreenRecorder(
                record: { [weak self] sound, hear in
                    self?.log.append("graba\(sound.mac ? " sonido" : "")\(sound.voice ? " voz" : "")")
                    self?.hear = hear
                },
                stop: { [weak self] in self?.log.append("para") }
            ),
            microphone: Microphone(
                ask: { [weak self] in self?.log.append("pide el micrófono"); return self?.answer ?? .refused },
                openSettings: { [weak self] in self?.log.append("abre Ajustes del Sistema") }
            )
        )
        module.start()
        return module
    }

    private func took() -> [String] { defer { log = [] }; return log }

    @Test("Un clic graba y otro para. El panel se cierra antes, para no salir en el vídeo")
    func recording() {
        let module = makeModule(), model = module.model
        model.press()
        // Sin la voz, el micrófono ni se nombra.
        #expect(took() == ["cierra el panel", "graba sonido"])
        // Mientras se elige qué grabar no ha empezado nada.
        #expect(model.session == RecordingSession())

        hear(.started)
        #expect(took() == ["end recording.result", "post recording.running ongoing", "quietTime(true, by: \"recording\")"])
        guard case .recording = model.session.state else { Issue.record("Debería estar grabando"); return }
        model.press()
        #expect(took() == ["para"])
        hear(.stopped)
        #expect(model.session.state == .saving && took().isEmpty)
        // Todavía no se puede empezar otra.
        model.press()
        #expect(took().isEmpty)

        hear(.saved(video))
        #expect(took() == ["post recording.result transient", "end recording.running", "quietTime(false, by: \"recording\")"])
        #expect(model.session.state == .idle && model.session.last == video && video.lengthText == "0:42")
    }

    @Test("Si algo sale mal lo dice, y el vídeo bueno de antes sigue a mano")
    func failure() {
        let module = makeModule(), model = module.model
        model.press()
        hear(.started)
        hear(.saved(video))
        model.press()
        _ = took()
        hear(.failed)
        #expect(took().first == "post recording.result critical")
        #expect(model.session.hasFailed && model.session.last == video && model.session.state == .idle)
        let result = Activity(id: "recording.result", module: "recording", priority: .critical, duration: nil)
        #expect(module.compactView(for: result).tint == .red)
        // Al empezar otra se olvida.
        hear(.started)
        #expect(!model.session.hasFailed)
        hear(.saved(video))
        #expect(module.compactView(for: result).tint == .green)
    }

    @Test("Con sonido o sin él se recuerda")
    func sound() {
        let module = makeModule()
        #expect(module.model.sound == RecordingSound(mac: true, voice: false))
        module.model.setMacSound(false)
        module.model.press()
        #expect(took().last == "graba")
        #expect(!makeModule().model.sound.mac)
    }

    @Test("La voz pide permiso al activarla y al grabar, porque macOS lo olvida en cada actualización")
    func voice() async throws {
        let module = makeModule(), model = module.model
        model.setVoice(true)
        try await eventually { model.sound.voice }
        #expect(took() == ["pide el micrófono"])
        #expect(makeModule().model.sound.voice)
        model.press()
        try await eventually { self.log.count == 3 }
        #expect(took() == ["pide el micrófono", "cierra el panel", "graba sonido voz"])
        model.setVoice(false)
        #expect(!model.sound.voice && took().isEmpty)
    }

    @Test("Si no hay permiso no graba mudo: se apaga la voz, y si macOS ya no pregunta lleva a sus Ajustes")
    func voiceNotAllowed() async throws {
        let module = makeModule(), model = module.model
        answer = .refused
        model.setVoice(true)
        try await eventually { self.log == ["pide el micrófono"] }
        try await Task.sleep(for: .milliseconds(20))
        #expect(!model.sound.voice)

        answer = .allowed
        model.setVoice(true)
        try await eventually { model.sound.voice }
        _ = took()
        answer = .blocked
        model.press()
        try await eventually { !model.sound.voice }
        #expect(took() == ["pide el micrófono", "abre Ajustes del Sistema"])
    }

    @Test("Apagar el módulo para la grabación y despierta a la mascota")
    func turningOff() {
        let module = makeModule()
        module.model.press()
        hear(.started)
        _ = took()
        module.stop()
        #expect(took() == ["para", "quietTime(false, by: \"recording\")"])
    }

    @Test("Grabando se ve en las alas, y al pulsar el botón el panel abierto se cierra")
    func onTheIsland() throws {
        let island = IslandController(sight: { _ in .clear })
        island.followsPointer = false
        var hear: (ScreenRecorder.Event) -> Void = { _ in }
        let module = RecordingModule(
            context: ModuleContext(post: { island.post($0) }, end: { island.end($0) }, closePanel: { island.send(.dismiss) }),
            recorder: ScreenRecorder(record: { hear = $1 }, stop: {}), microphone: Microphone(ask: { .refused }, openSettings: {})
        )
        module.start()
        island.update(try farAway(), isDisplayAwake: true)
        island.send(.click)
        #expect(island.model.phase == .expanded)
        module.model.press()
        #expect(island.model.phase == .idle)
        hear(.started)
        #expect(island.model.phase == .compact)
    }
}

@Suite("Clics en la tarjeta de grabar")
struct RecordingClickTests {
    @Test("Están los botones que tocan en cada momento, y responden")
    func buttons() throws {
        let island = IslandModel(), recording = RecordingModel(), panel = OverlayPanel(level: .island)
        let content = IslandHostingView(rootView: IslandView(model: island, showsGuides: false))
        content.sizingOptions = []
        content.safeAreaRegions = []
        panel.contentView = content
        panel.setFrame(try farAway().panelFrame(size: DesignTokens.panelSize), display: true)
        panel.orderFrontRegardless()
        island.notch = CGRect(x: 148, y: 0, width: 184, height: 33)
        var metrics = DesignTokens.island
        metrics.expandedSize.height = DesignTokens.expandedHeight(rows: 1)
        island.phase = .expanded
        island.content = .expanded([.init(id: "r", view: AnyView(RecordingPanel(model: recording)))])
        island.layout = IslandLayout(phase: .expanded, notch: island.notch, wings: .none, trailingGap: 264, metrics: metrics)
        var events: [String] = []
        recording.press = { events.append("graba o para") }
        recording.setMacSound = { recording.sound.mac = $0; events.append("sonido") }
        recording.setVoice = { recording.sound.voice = $0; events.append("voz") }
        recording.reveal = { events.append($0.lastPathComponent) }

        /// Pulsa a lo largo de toda la tarjeta y apunta qué ha contestado.
        func sweep() throws -> [String] {
            content.layoutSubtreeIfNeeded()
            events = []
            for x in stride(from: 74.0, to: 416, by: 6) { try press(CGPoint(x: x, y: 60), in: panel) }
            return NSOrderedSet(array: events).array as? [String] ?? []
        }
        #expect(try sweep() == ["sonido", "voz", "graba o para"])
        recording.session.hear(.started, at: .now)
        #expect(try sweep() == ["graba o para"])
        recording.session.hear(.stopped, at: .now)
        #expect(try sweep() == [])
        recording.session.hear(.saved(video), at: .now)
        #expect(try sweep() == ["sonido", "voz", "a.mp4", "graba o para"])
    }
}

@Suite("Vídeo de la grabación")
struct ScreenCaptureTests {
    @Test("H.264 hasta donde llega el chip, y HEVC en pantallas más grandes")
    func codec() {
        #expect(ScreenCapture.codec(width: 3420, height: 2214) == .h264)
        #expect(ScreenCapture.codec(width: 4096, height: 2304) == .h264)
        #expect(ScreenCapture.codec(width: 5120, height: 2880) == .hevc)
        #expect(ScreenCapture.codec(width: 1440, height: 2560) == .hevc)
    }

    @Test("El nombre lleva la fecha, en un orden que las deja seguidas")
    func fileName() throws {
        let date = try #require(Calendar.wall.date(from: DateComponents(year: 2026, month: 12, day: 4, hour: 13, minute: 5, second: 9)))
        #expect(ScreenCapture.fileName(at: date) == "Recording 2026-12-04 13.05.09")
    }

    /// Una app puede grabar sus propias ventanas sin permiso, así que esto no le pregunta nada a nadie.
    @Test("Graba de verdad: el vídeo se abre, mide lo que la ventana y conserva los colores", .enabled(if: isScreenOn))
    func realVideo() async throws {
        let folder = URL.temporaryDirectory.appending(path: "PetNotch-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let window = NSWindow(contentRect: CGRect(x: 40, y: 40, width: 200, height: 120), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        // Detrás del fondo de escritorio: no se ve.
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) - 1)
        window.backgroundColor = NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
        window.orderFrontRegardless()
        defer { window.close() }

        let capture = ScreenCapture()
        var events: [ScreenRecorder.Event] = []
        capture.hear = { events.append($0) }
        // Con la ventana quieta y sin nada que suene, el vídeo acabaría en su primer fotograma.
        capture.sound.mac = false
        // Hasta que macOS la pone en pantalla, dice que mide cero.
        var shown: SCWindow?
        for _ in 0..<100 where shown == nil {
            try await Task.sleep(for: .milliseconds(20))
            shown = try await SCShareableContent.currentProcess.windows.first { $0.windowID == window.windowNumber && $0.isOnScreen }
        }
        let filter = SCContentFilter(desktopIndependentWindow: try #require(shown))
        let mac = ScreenCapture.options(for: filter, sound: RecordingSound(mac: true, voice: false))
        // Las ventanas de las pruebas no tienen sombra, así que esto no se ve en el vídeo.
        #expect(mac.ignoreShadowsSingleWindow && mac.capturesAudio && mac.excludesCurrentProcessAudio && !mac.captureMicrophone)
        let voice = ScreenCapture.options(for: filter, sound: RecordingSound(mac: false, voice: true))
        #expect(!voice.capturesAudio && voice.captureMicrophone)
        capture.record(filter, in: folder)
        try await eventually(within: .seconds(10)) { !events.isEmpty }
        #expect(events == [.started])
        try await Task.sleep(for: .milliseconds(600))
        capture.stop()
        try await eventually(within: .seconds(10)) { events.count == 3 }
        #expect(events[1] == .stopped)
        guard case .saved(let recording) = events[2] else { Issue.record("Sin vídeo"); return }
        #expect(recording.length > .milliseconds(300) && recording.file.deletingLastPathComponent().path == folder.path)
        #expect(recording.file.pathExtension == "mp4")

        let asset = AVURLAsset(url: recording.file)
        let image = try await AVAssetImageGenerator(asset: asset).image(at: .zero).image
        let scale = window.backingScaleFactor
        #expect(image.width == Int(200 * scale) && image.height == Int(120 * scale))
        let color = try Raster(image).color(image.width / 2, image.height / 2)
        #expect(color >> 16 > 245 && color >> 8 & 0xFF < 12 && color & 0xFF < 12, "\(String(color, radix: 16))")
    }
}

@Suite("Juntar la voz y el sonido")
struct SoundMixerTests {
    private let folder = URL.temporaryDirectory.appending(path: "PetNotch-\(UUID().uuidString)")

    /// Un vídeo de dos segundos, y una nota por pista. La segunda empieza un segundo más tarde, como quien tarda en hablar.
    private func makeVideo(notes: [Double]) async throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let picture = folder.appending(path: "imagen.mov"), writer = try AVAssetWriter(url: picture, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 320, AVVideoHeightKey: 200,
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: nil)
        writer.add(input)
        #expect(writer.startWriting())
        writer.startSession(atSourceTime: .zero)
        for i in 0...20 {
            var buffer: CVPixelBuffer?
            CVPixelBufferCreate(nil, 320, 200, kCVPixelFormatType_32BGRA, nil, &buffer)
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(2)) }
            #expect(adaptor.append(try #require(buffer), withPresentationTime: CMTime(value: CMTimeValue(i), timescale: 10)))
        }
        input.markAsFinished()
        await writer.finishWriting()

        let movie = AVMutableComposition()
        func add(_ file: URL, _ type: AVMediaType, at start: Double) async throws {
            let asset = AVURLAsset(url: file), source = try #require(try await asset.loadTracks(withMediaType: type).first)
            let track = try #require(movie.addMutableTrack(withMediaType: type, preferredTrackID: kCMPersistentTrackID_Invalid))
            let range = try await source.load(.timeRange)
            // Sin el archivo abierto, su pista no vale.
            try withExtendedLifetime(asset) { try track.insertTimeRange(range, of: source, at: CMTime(seconds: start, preferredTimescale: 600)) }
        }
        try await add(picture, .video, at: 0)
        for (i, note) in notes.enumerated() { try await add(try tone(note, seconds: 2 - Double(i)), .audio, at: Double(i)) }
        let file = folder.appending(path: "Recording.mov"), export = try #require(AVAssetExportSession(asset: movie, presetName: AVAssetExportPresetPassthrough))
        try await export.export(to: file, as: .mov)
        return file
    }

    private func tone(_ hertz: Double, seconds: Double) throws -> URL {
        let url = folder.appending(path: "\(hertz).caf")
        let file = try AVAudioFile(forWriting: url, settings: [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 48_000, AVNumberOfChannelsKey: 1])
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(48_000 * seconds)))
        buffer.frameLength = buffer.frameCapacity
        let samples = try #require(buffer.floatChannelData)[0]
        for i in 0..<Int(buffer.frameLength) { samples[i] = Float(sin(2 * .pi * hertz * Double(i) / 48_000) * 0.3) }
        try file.write(from: buffer)
        return url
    }

    /// Cuánto se oye una nota en medio segundo de la primera pista, que es la que ponen todos.
    private func loudness(of hertz: Double, in file: URL, at start: Double) throws -> Double {
        let sound = try AVAudioFile(forReading: file), rate = sound.processingFormat.sampleRate
        sound.framePosition = AVAudioFramePosition(start * rate)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: sound.processingFormat, frameCapacity: AVAudioFrameCount(rate / 2)))
        try sound.read(into: buffer, frameCount: buffer.frameCapacity)
        let samples = try #require(buffer.floatChannelData)[0]
        let (x, y) = (0..<Int(buffer.frameLength)).reduce((0.0, 0.0)) {
            let angle = 2 * .pi * hertz * Double($1) / rate
            return ($0.0 + Double(samples[$1]) * cos(angle), $0.1 + Double(samples[$1]) * sin(angle))
        }
        return 2 * (x * x + y * y).squareRoot() / Double(buffer.frameLength)
    }

    @Test("Quedan en una sola pista, cada cosa en su momento, y la imagen no se toca")
    func joins() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let original = try await makeVideo(notes: [440, 1500])
        #expect(try await AVURLAsset(url: original).loadTracks(withMediaType: .audio).count == 2)
        #expect(try loudness(of: 1500, in: original, at: 1.3) < 0.01)
        let picture = try await pictureBytes(of: original)

        let file = await SoundMixer.join(original)
        #expect(file.lastPathComponent == "Recording.mp4" && !FileManager.default.fileExists(atPath: original.path))
        #expect(try await AVURLAsset(url: file).loadTracks(withMediaType: .audio).count == 1)
        #expect(try loudness(of: 440, in: file, at: 0.3) > 0.15 && loudness(of: 1500, in: file, at: 0.3) < 0.01)
        #expect(try loudness(of: 440, in: file, at: 1.3) > 0.15 && loudness(of: 1500, in: file, at: 1.3) > 0.15)
        #expect(try await pictureBytes(of: file) == picture)
        #expect(try await abs(AVURLAsset(url: file).load(.duration).seconds - 2.1) < 0.2)
    }

    @Test("Si no puede, el original se queda donde estaba")
    func keepsOriginal() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let mute = try await makeVideo(notes: [])
        #expect(await SoundMixer.join(mute) == mute && FileManager.default.fileExists(atPath: mute.path))
        let broken = folder.appending(path: "Rota.mov")
        try Data("no es un vídeo".utf8).write(to: broken)
        #expect(await SoundMixer.join(broken) == broken && FileManager.default.fileExists(atPath: broken.path))
        #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "Rota.mp4").path))
    }

    /// La imagen comprimida, tal como está en el archivo.
    private func pictureBytes(of file: URL) async throws -> Data {
        let asset = AVURLAsset(url: file), track = try #require(try await asset.loadTracks(withMediaType: .video).first)
        let reader = try AVAssetReader(asset: asset), output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        reader.add(output)
        reader.startReading()
        var bytes = Data()
        while let sample = output.copyNextSampleBuffer() { if let block = sample.dataBuffer { bytes += try block.dataBytes() } }
        return bytes
    }
}

/// Apagada no se dibuja nada. Con la sesión bloqueada, sí.
nonisolated private let isScreenOn = CGDisplayIsAsleep(CGMainDisplayID()) == 0
