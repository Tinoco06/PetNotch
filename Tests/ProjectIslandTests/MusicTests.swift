import AppKit
import IslandCore
@testable import ProjectIsland
import Testing

/// Los avisos, tal como los mandan esas apps.
private func info(_ state: String, _ title: String? = "Clair de lune", artist: String? = "Debussy") -> [AnyHashable: Any] {
    var info: [AnyHashable: Any] = ["Player State": state, "Album": "Suite bergamasque", "Total Time": 302_000]
    info["Name"] = title
    info["Artist"] = artist
    return info
}

@Suite("Lo que suena")
struct MusicDeckTests {
    @Test("Entiende los avisos de las dos apps, y lo que no es una canción no lo es")
    func reading() throws {
        for player in MusicPlayer.allCases {
            let news = try #require(Track.read(info("Playing"), from: player))
            #expect(news.isPlaying && news.track == Track(title: "Clair de lune", artist: "Debussy", album: "Suite bergamasque", player: player))
        }
        #expect(Track.read(info("Paused"), from: .music)?.isPlaying == false)
        #expect(Track.read(info("Playing", artist: nil), from: .music)?.track.artist == "")
        #expect(Track.read(info("Stopped"), from: .music) == nil)
        #expect(Track.read(info("Playing", "  "), from: .music) == nil)
        #expect(Track.read(info("Playing", nil), from: .music) == nil)
        #expect(Track.read(nil, from: .spotify) == nil)
        #expect(Track.read(info("Playing", String(repeating: "a", count: 9000)), from: .music)?.track.title.count == 200)
    }

    @Test("Una canción se anuncia una vez, aunque Music repita el aviso, y seguir tras una pausa no la repite")
    func changes() {
        var deck = MusicDeck()
        #expect(deck.hear(Track.read(info("Playing"), from: .music), from: .music) == .song)
        #expect(deck.hear(Track.read(info("Playing"), from: .music), from: .music) == nil)
        #expect(deck.hear(Track.read(info("Paused"), from: .music), from: .music) == .silence)
        #expect(deck.track != nil && !deck.isPlaying)
        #expect(deck.hear(Track.read(info("Playing"), from: .music), from: .music) == .resumed)
        #expect(deck.hear(Track.read(info("Playing", "Otra"), from: .music), from: .music) == .song)
        #expect(deck.hear(nil, from: .music) == .silence)
        #expect(deck.track == nil && deck.hear(nil, from: .music) == nil)
    }

    @Test("Con las dos abiertas manda la que suena, y que la otra se pare no la calla")
    func twoPlayers() {
        var deck = MusicDeck()
        _ = deck.hear(Track.read(info("Playing"), from: .music), from: .music)
        #expect(deck.hear(Track.read(info("Playing", "Otra"), from: .spotify), from: .spotify) == .song)
        #expect(deck.track?.player == .spotify)
        #expect(deck.hear(Track.read(info("Paused"), from: .music), from: .music) == nil)
        #expect(deck.hear(nil, from: .music) == nil)
        #expect(deck.isPlaying && deck.track?.title == "Otra")
    }
}

@Suite("Módulo de música")
final class MusicModuleTests {
    private var log: [String] = [], sent: [String] = []
    private var answer = MusicRemote.Answer.done
    private var picture: Data?

    private lazy var module: MusicModule = {
        let module = MusicModule(
            context: ModuleContext(
                post: { [weak self] in self?.log.append("post \($0.id)") }, end: { [weak self] in self?.log.append("end \($0)") },
                tellPet: { [weak self] in self?.log.append("\($0)") }
            ),
            remote: MusicRemote(
                // Puede llegar cuando la prueba ya ha acabado.
                send: { [weak self] command, player in self?.sent.append("\(command) \(player)"); return self?.answer ?? .failed },
                isAllowed: { [weak self] _ in self?.answer == .done }, artwork: { [weak self] _ in self?.picture }
            )
        )
        module.start()
        return module
    }()

    @Test("Sin nada puesto no tiene tarjeta, y con una canción avisa y la mascota baila")
    func song() {
        #expect(module.panel == nil)
        module.hear(Track.read(info("Playing"), from: .music), from: .music)
        #expect(log == ["post music.song", "music(true)"] && module.panel != nil)
        log = []
        module.hear(Track.read(info("Paused"), from: .music), from: .music)
        #expect(log == ["end music.song", "music(false)"] && module.panel != nil)
        module.hear(nil, from: .music)
        #expect(module.panel == nil)
    }

    @Test("Llega por el mismo camino que usan Music y Spotify, y al apagar el módulo deja de escuchar")
    func notifications() async throws {
        func post(_ title: String) {
            DistributedNotificationCenter.default().postNotificationName(
                MusicPlayer.spotify.notification, object: nil, userInfo: info("Playing", title), deliverImmediately: true
            )
        }
        // Un título que no puede ser el de nadie que esté escuchando música mientras se prueba.
        let title = UUID().uuidString
        _ = module
        post(title)
        try await eventually { self.module.model.deck.track?.title == title }
        module.stop()
        #expect(log.last == "music(false)")
        post("otra")
        try await Task.sleep(for: .milliseconds(200))
        #expect(module.model.deck.track?.title == title)
    }

    @Test("Los botones hablan con la app que suena. Si macOS no los deja, la tarjeta lo dice")
    func buttons() async throws {
        module.model.press(.next)
        try await Task.sleep(for: .milliseconds(50))
        #expect(sent.isEmpty)

        module.hear(Track.read(info("Playing"), from: .spotify), from: .spotify)
        module.model.press(.next)
        try await eventually { self.sent == ["next spotify"] }
        #expect(!module.model.isDenied)
        answer = .denied
        module.model.press(.toggle)
        try await eventually { self.module.model.isDenied }
        answer = .done
        module.model.press(.toggle)
        try await eventually { !self.module.model.isDenied }
    }

    @Test("Si das el permiso más tarde, los botones vuelven al abrir la tarjeta")
    func allowedLater() async throws {
        module.hear(Track.read(info("Playing"), from: .music), from: .music)
        answer = .denied
        module.model.press(.toggle)
        try await eventually { self.module.model.isDenied }
        #expect(module.options != nil)
        await module.model.recheck()
        #expect(module.model.isDenied)
        answer = .done
        await module.model.recheck()
        #expect(!module.model.isDenied && module.options == nil)
    }

    @Test("Las carátulas se guardan en pequeño, y lo que no es una imagen no vale")
    func thumbnail() throws {
        let big = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 3000, pixelsHigh: 2000, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )?.representation(using: .jpeg, properties: [:]))
        let small = try #require(MusicRemote.thumbnail(of: big).flatMap(NSBitmapImageRep.init(data:)))
        #expect(small.pixelsWide == 102 && small.pixelsHigh == 68)
        #expect(MusicRemote.thumbnail(of: Data("no".utf8)) == nil)
    }

    @Test("La carátula es la de la canción que suena, y al cambiar no se queda la anterior")
    func artwork() async throws {
        picture = NSImage(systemSymbolName: "star", accessibilityDescription: nil)?.tiffRepresentation
        module.hear(Track.read(info("Playing"), from: .music), from: .music)
        try await eventually { self.module.model.artwork != nil }
        picture = nil
        module.hear(Track.read(info("Playing", "Otra"), from: .music), from: .music)
        #expect(module.model.artwork == nil)
        try await Task.sleep(for: .milliseconds(50))
        #expect(module.model.artwork == nil)
    }
}

@Suite("Órdenes a la app de música")
struct MusicEventTests {
    @Test("Con la app cerrada no se manda nada: así nunca se abre sola")
    func closedApp() {
        for player in MusicPlayer.allCases where NSRunningApplication.runningApplications(withBundleIdentifier: player.rawValue).isEmpty {
            for command in MusicRemote.Command.allCases { #expect(MusicEvents.command(command, to: player) == nil) }
            #expect(!MusicEvents.isAllowed(for: player))
        }
    }

    @Test("La carátula se pide como lo haría AppleScript")
    func artworkSpecifier() throws {
        let track = try #require(MusicEvents.property("pTrk", of: .null()))
        let artwork = try #require(MusicEvents.element("cArt", index: 1, of: track))
        let data = try #require(MusicEvents.property("pRaw", of: artwork))
        #expect(data.descriptorType == MusicEvents.code("obj "))
        func part(_ descriptor: NSAppleEventDescriptor, _ key: String) throws -> NSAppleEventDescriptor {
            try #require(descriptor.forKeyword(MusicEvents.code(key)))
        }
        #expect(try part(data, "want").typeCodeValue == MusicEvents.code("prop"))
        #expect(try part(data, "form").enumCodeValue == MusicEvents.code("prop"))
        #expect(try part(data, "seld").typeCodeValue == MusicEvents.code("pRaw"))
        let inner = try part(data, "from")
        #expect(try part(inner, "want").typeCodeValue == MusicEvents.code("cArt"))
        #expect(try part(inner, "form").enumCodeValue == MusicEvents.code("indx"))
        #expect(try part(inner, "seld").int32Value == 1)
        #expect(try part(part(inner, "from"), "seld").typeCodeValue == MusicEvents.code("pTrk"))
    }

    @Test("Los códigos son los del diccionario de Music de este Mac")
    func dictionary() throws {
        let file = URL(filePath: "/System/Applications/Music.app/Contents/Resources/com.apple.Music.sdef")
        let dictionary = try String(contentsOf: file, encoding: .utf8)
        for code in ["name=\"playpause\" code=\"hookPlPs\"", "name=\"next track\" code=\"hookNext\"", "name=\"back track\" code=\"hookBack\"",
                     "name=\"current track\" code=\"pTrk\"", "name=\"artwork\" code=\"cArt\"", "name=\"raw data\" code=\"pRaw\""] {
            #expect(dictionary.contains(code), "\(code)")
        }
    }
}
