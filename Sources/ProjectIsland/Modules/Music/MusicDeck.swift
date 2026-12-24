import Foundation

/// Las apps que avisan a las demás de lo que suena. No hay una forma pública de saberlo de cualquiera.
enum MusicPlayer: String, CaseIterable {
    case music = "com.apple.Music"
    case spotify = "com.spotify.client"

    var name: String { self == .music ? "Music" : "Spotify" }

    /// La que mandan con cada cambio. Leerla no pide ningún permiso.
    var notification: Notification.Name {
        switch self {
        case .music: Notification.Name("com.apple.Music.playerInfo")
        case .spotify: Notification.Name("com.spotify.client.PlaybackStateChanged")
        }
    }
}

struct Track: Equatable {
    let title: String
    let artist: String
    let album: String
    let player: MusicPlayer

    /// Lo que cuenta el aviso de una de esas apps.
    /// - Returns: `nil` si no hay nada puesto.
    static func read(_ info: [AnyHashable: Any]?, from player: MusicPlayer) -> (track: Track, isPlaying: Bool)? {
        // Cualquier app puede mandar uno de estos avisos: que un texto enorme no llegue a la pantalla.
        func text(_ key: String) -> String {
            String((info?[key] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(200))
        }
        let state = text("Player State"), title = text("Name")
        guard state != "Stopped", !title.isEmpty else { return nil }
        return (Track(title: title, artist: text("Artist"), album: text("Album"), player: player), state == "Playing")
    }
}

/// Qué suena, juntando lo que cuentan las dos apps.
struct MusicDeck: Equatable {
    enum Change: Equatable {
        /// Una canción nueva, o la primera que se oye.
        case song
        /// Sigue la misma, tras una pausa.
        case resumed
        case silence
    }

    private(set) var track: Track?
    private(set) var isPlaying = false

    /// - Parameter news: `nil` si esa app se ha parado o se ha cerrado.
    /// - Returns: `nil` si no cambia nada. Music repite sus avisos.
    mutating func hear(_ news: (track: Track, isPlaying: Bool)?, from player: MusicPlayer) -> Change? {
        guard let news, news.isPlaying else {
            // Que una se pare no calla a la otra.
            guard track == nil || track?.player == player else { return nil }
            let wasPlaying = isPlaying
            (track, isPlaying) = (news?.track, false)
            return wasPlaying ? .silence : nil
        }
        let old = self
        (track, isPlaying) = (news.track, true)
        if old.track != news.track { return .song }
        return old.isPlaying ? nil : .resumed
    }
}
