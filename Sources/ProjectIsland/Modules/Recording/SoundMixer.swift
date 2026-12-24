import AVFoundation
import os

/// Deja en una sola las pistas de sonido de un vídeo.
///
/// macOS puede guardar por separado lo que suena en el Mac y la voz. QuickTime reproduce las dos, pero YouTube,
/// Slack o VLC solo una: al compartirlo, la voz se perdería. La imagen se copia tal cual, sin volver a
/// comprimirla.
nonisolated enum SoundMixer {
    private typealias Source = AVAssetReaderOutput.Provider<CMReadySampleBuffer<CMSampleBuffer.DynamicContent>>
    private typealias Target = AVAssetWriterInput.SampleBufferReceiver
    private struct Incomplete: Error {}

    private static let log = Logger(category: "recording")

    /// Lo pasa a MP4 y borra el original, que solo desaparece si el nuevo está entero.
    /// - Returns: el que vale. Si algo falla, el original.
    @concurrent static func join(_ original: URL) async -> URL {
        let target = original.deletingPathExtension().appendingPathExtension("mp4"), files = FileManager.default
        do {
            // En el mismo disco, y macOS lo borra si la app se cierra a mitad.
            let scratch = try files.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: original, create: true)
            defer { try? files.removeItem(at: scratch) }
            let draft = scratch.appending(path: target.lastPathComponent)
            try await mix(original, into: draft)
            let before = try await AVURLAsset(url: original).load(.duration), after = try await AVURLAsset(url: draft).load(.duration)
            guard abs(before.seconds - after.seconds) < 0.5 else { throw Incomplete() }
            try files.moveItem(at: draft, to: target)
            try? files.removeItem(at: original)
            return target
        } catch {
            log.error("el sonido se queda en pistas separadas: \((error as NSError).domain, privacy: .public) \((error as NSError).code)")
            return original
        }
    }

    private static func mix(_ source: URL, into target: URL) async throws {
        let asset = AVURLAsset(url: source)
        guard let picture = try await asset.loadTracks(withMediaType: .video).first else { throw Incomplete() }
        let sounds = try await asset.loadTracks(withMediaType: .audio), format = try await picture.load(.formatDescriptions).first
        log.notice("pistas de sonido: \(sounds.count)")
        // Sin ninguna, AVFoundation cerraría la app.
        guard !sounds.isEmpty else { throw Incomplete() }

        let reader = try AVAssetReader(asset: asset), writer = try AVAssetWriter(url: target, fileType: .mp4)
        let pictureSource = reader.outputProvider(for: AVAssetReaderTrackOutput(track: picture, outputSettings: nil))
        let pictureTarget = writer.inputReceiver(for: AVAssetWriterInput(mediaType: .video, outputSettings: nil, sourceFormatHint: format))
        let soundSource = reader.outputProvider(for: AVAssetReaderAudioMixOutput(audioTracks: sounds, audioSettings: nil))
        let soundTarget = writer.inputReceiver(for: AVAssetWriterInput(mediaType: .audio, outputSettings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48_000, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 192_000,
        ]))
        try reader.start()
        try writer.start()
        writer.startSession(atSourceTime: .zero)
        // A la vez: en el archivo van intercaladas, y una sola acabaría esperando a la otra.
        async let first: Void = copy(pictureSource, to: pictureTarget)
        async let second: Void = copy(soundSource, to: soundTarget)
        _ = try await (first, second)
        await writer.finishWriting()
        if writer.status != .completed { throw writer.error ?? Incomplete() }
    }

    private static func copy(_ source: sending Source, to target: sending Target) async throws {
        while let sample = try await source.next() { try await target.append(sample) }
        target.finish()
    }
}
