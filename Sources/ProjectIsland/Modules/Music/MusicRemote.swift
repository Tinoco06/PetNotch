import AppKit

/// Manda órdenes a la app de música.
///
/// Es lo único de PetNotch que pide un permiso: macOS pregunta la primera vez que se pulsa un botón, y
/// el usuario puede quitarlo en Ajustes del Sistema.
struct MusicRemote {
    enum Command: CaseIterable { case toggle, next, previous }
    enum Answer: Equatable {
        case done
        /// El usuario ha dicho que no, ahora o antes.
        case denied
        case failed
    }

    var send: @MainActor (Command, MusicPlayer) async -> Answer
    /// Si ya hay permiso, sin pedirlo.
    var isAllowed: @MainActor (MusicPlayer) async -> Bool
    /// La carátula en pequeño, si ya hay permiso. Nunca lo pide.
    var artwork: @MainActor (MusicPlayer) async -> Data?

    static let system = MusicRemote(
        send: { command, player in
            await background {
                guard let event = MusicEvents.command(command, to: player) else { return .failed }
                // Puede tardar lo que tarde el usuario en contestar a macOS.
                return MusicEvents.answer(to: event, timeout: 120).0
            }
        },
        isAllowed: { player in await background { MusicEvents.isAllowed(for: player) } },
        artwork: { player in
            // Spotify solo da la dirección de la imagen, y descargarla sería usar la red.
            guard player == .music else { return nil }
            return await background {
                guard MusicEvents.isAllowed(for: player), let event = MusicEvents.artworkRequest() else { return nil }
                return MusicEvents.answer(to: event, timeout: 5).1.flatMap { thumbnail(of: $0.data) }
            }
        }
    )

    /// Una carátula puede medir 3000 píxeles: abierta ocuparía más que toda la app. Se ve a 34 puntos.
    nonisolated static func thumbnail(of data: Data, side: Int = 102) -> Data? {
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: side,
        ] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options)
        else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }

    /// Fuera del hilo principal: mandar un evento espera la respuesta.
    private static func background<Value: Sendable>(_ work: @escaping @Sendable () -> Value) async -> Value {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async { continuation.resume(returning: work()) }
        }
    }
}

/// Los Apple Events, según el diccionario de cada app.
nonisolated enum MusicEvents {
    private static let denied = Int(errAEEventNotPermitted)

    static func command(_ command: MusicRemote.Command, to player: MusicPlayer) -> NSAppleEventDescriptor? {
        let (eventClass, id): (String, String) = switch (player, command) {
        case (.music, .toggle): ("hook", "PlPs")
        case (.music, .next): ("hook", "Next")
        // Como el botón de Music: al principio de la canción o, si ya está ahí, la anterior.
        case (.music, .previous): ("hook", "Back")
        case (.spotify, .toggle): ("spfy", "PlPs")
        case (.spotify, .next): ("spfy", "Next")
        case (.spotify, .previous): ("spfy", "Prev")
        }
        return event(eventClass, id, to: player)
    }

    /// `get raw data of artwork 1 of current track`: la imagen tal como la guarda Music, en JPEG o PNG.
    static func artworkRequest() -> NSAppleEventDescriptor? {
        let track = property("pTrk", of: .null())
        let artwork = track.flatMap { element("cArt", index: 1, of: $0) }
        guard let data = artwork.flatMap({ property("pRaw", of: $0) }), let event = event("core", "getd", to: .music) else { return nil }
        event.setParam(data, forKeyword: keyDirectObject)
        return event
    }

    static func answer(to event: NSAppleEventDescriptor, timeout: TimeInterval) -> (MusicRemote.Answer, NSAppleEventDescriptor?) {
        do {
            let reply = try event.sendEvent(options: [.waitForReply], timeout: timeout)
            let error = reply.paramDescriptor(forKeyword: keyErrorNumber)?.int32Value ?? 0
            return (error == 0 ? .done : .failed, reply.paramDescriptor(forKeyword: keyDirectObject))
        } catch {
            return ((error as NSError).code == denied ? .denied : .failed, nil)
        }
    }

    /// Sin preguntar al usuario.
    static func isAllowed(for player: MusicPlayer) -> Bool {
        let target = NSAppleEventDescriptor(bundleIdentifier: player.rawValue)
        guard let description = target.aeDesc else { return false }
        return AEDeterminePermissionToAutomateTarget(description, typeWildCard, typeWildCard, false) == noErr
    }

    // MARK: Piezas

    static func code(_ text: String) -> FourCharCode { text.utf8.reduce(0) { $0 << 8 | FourCharCode($1) } }

    private static func event(_ eventClass: String, _ id: String, to player: MusicPlayer) -> NSAppleEventDescriptor? {
        // Un evento a una app cerrada fallaría, pero mejor no intentarlo: nunca debe abrirla.
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: player.rawValue).isEmpty else { return nil }
        return NSAppleEventDescriptor(
            eventClass: code(eventClass), eventID: code(id), targetDescriptor: NSAppleEventDescriptor(bundleIdentifier: player.rawValue),
            returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID)
        )
    }

    static func property(_ name: String, of container: NSAppleEventDescriptor) -> NSAppleEventDescriptor? {
        specifier("prop", form: "prop", key: NSAppleEventDescriptor(typeCode: code(name)), of: container)
    }

    static func element(_ type: String, index: Int32, of container: NSAppleEventDescriptor) -> NSAppleEventDescriptor? {
        specifier(type, form: "indx", key: NSAppleEventDescriptor(int32: index), of: container)
    }

    private static func specifier(
        _ type: String, form: String, key: NSAppleEventDescriptor, of container: NSAppleEventDescriptor
    ) -> NSAppleEventDescriptor? {
        let record = NSAppleEventDescriptor.record()
        record.setDescriptor(NSAppleEventDescriptor(typeCode: code(type)), forKeyword: AEKeyword(keyAEDesiredClass))
        record.setDescriptor(NSAppleEventDescriptor(enumCode: code(form)), forKeyword: AEKeyword(keyAEKeyForm))
        record.setDescriptor(key, forKeyword: AEKeyword(keyAEKeyData))
        record.setDescriptor(container, forKeyword: AEKeyword(keyAEContainer))
        return record.coerce(toDescriptorType: DescType(typeObjectSpecifier))
    }
}
