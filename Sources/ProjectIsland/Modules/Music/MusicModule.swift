import AppKit
import IslandCore
import os
import SwiftUI

/// Lo que suena en Music o Spotify. Lo cuentan ellas mismas con cada cambio: no se pregunta nada y no
/// hace falta ningún permiso, salvo para los botones.
final class MusicModule: NSObject, IslandModule {
    static let descriptor = ModuleDescriptor(
        id: "music", name: String(localized: "Music"),
        note: String(localized: "What’s playing in Music or Spotify. The first time you press a button, macOS asks for your permission.")
    )
    private static let song = "music.song"

    let model = MusicModel()

    private let log = Logger(category: "music")
    private let context: ModuleContext
    private let remote: MusicRemote
    /// Una carátula puede llegar cuando ya suena otra canción.
    private var artworkTask: Task<Void, Never>?

    convenience init(context: ModuleContext) { self.init(context: context, remote: .system) }

    init(context: ModuleContext, remote: MusicRemote) {
        self.context = context
        self.remote = remote
    }

    func start() {
        model.press = { [weak self] in self?.press($0) }
        model.recheck = { [weak self] in await self?.recheckPermission() }
        for player in MusicPlayer.allCases {
            // Sin `deliverImmediately`, macOS los guarda hasta que la app esté activa, que es nunca.
            DistributedNotificationCenter.default().addObserver(
                self, selector: #selector(playerChanged), name: player.notification, object: nil,
                suspensionBehavior: .deliverImmediately
            )
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(appClosed), name: NSWorkspace.didTerminateApplicationNotification, object: nil
        )
    }

    func stop() {
        DistributedNotificationCenter.default().removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        artworkTask?.cancel()
        if model.deck.isPlaying { context.tellPet(.music(false)) }
    }

    @objc private func playerChanged(_ notification: Notification) {
        guard let player = MusicPlayer.allCases.first(where: { $0.notification == notification.name }) else { return }
        hear(Track.read(notification.userInfo, from: player), from: player)
    }

    @objc private func appClosed(_ notification: Notification) {
        let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        if let player = app?.bundleIdentifier.flatMap(MusicPlayer.init) { hear(nil, from: player) }
    }

    /// También lo usa la demo, para enseñar una canción sin que suene.
    func hear(_ news: (track: Track, isPlaying: Bool)?, from player: MusicPlayer) {
        switch model.deck.hear(news, from: player) {
        case nil: return
        case .song:
            loadArtwork()
            context.post(Activity(id: Self.song, module: Self.descriptor.id, priority: .transient, duration: .seconds(5)))
            context.tellPet(.music(true))
        case .resumed: context.tellPet(.music(true))
        case .silence:
            context.end(Self.song)
            context.tellPet(.music(false))
        }
        // Sin el título: es cosa del usuario.
        log.notice("música: \(self.model.deck.isPlaying ? "suena" : "parada", privacy: .public)")
    }

    private func loadArtwork() {
        artworkTask?.cancel()
        model.artwork = nil
        guard let track = model.deck.track else { return }
        artworkTask = Task { [remote, model] in
            let image = await remote.artwork(track.player).flatMap(NSImage.init(data:))
            guard !Task.isCancelled, model.deck.track == track else { return }
            model.artwork = image
        }
    }

    private func press(_ command: MusicRemote.Command) {
        guard let track = model.deck.track else { return }
        Task { [weak self, remote] in
            let answer = await remote.send(command, track.player)
            guard let self else { return }
            model.isDenied = answer == .denied
            // Con el permiso recién dado, ya se puede pedir la carátula.
            if answer == .done, command == .toggle, model.artwork == nil { loadArtwork() }
            if answer != .done { log.notice("música: el botón no ha hecho nada, \("\(answer)", privacy: .public)") }
        }
    }

    /// El usuario pudo cambiar de idea en Ajustes del Sistema. macOS no avisa: se mira al enseñar la tarjeta.
    private func recheckPermission() async {
        guard model.isDenied, let player = model.deck.track?.player, await remote.isAllowed(player) else { return }
        model.isDenied = false
        if model.artwork == nil { loadArtwork() }
    }

    func compactView(for activity: Activity) -> CompactView {
        CompactView(tint: .pink) { SongLine(model: model) }
    }

    var panel: AnyView? { model.deck.track == nil ? nil : AnyView(MusicPanel(model: model)) }
    var options: AnyView? { model.isDenied ? AnyView(MusicPermission(model: model)) : nil }
}

@Observable
final class MusicModel {
    var deck = MusicDeck()
    var artwork: NSImage?
    /// macOS no deja usar los botones porque el usuario dijo que no.
    var isDenied = false

    /// Los pone el módulo.
    @ObservationIgnored var press: (MusicRemote.Command) -> Void = { _ in }
    @ObservationIgnored var recheck: () async -> Void = {}

    /// La página de Ajustes del Sistema donde se cambia de idea.
    static let permissionSettings = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")
}
