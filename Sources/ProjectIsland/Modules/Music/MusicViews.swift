import SwiftUI

/// La carátula o, si no se tiene, el icono de la app que suena.
struct Artwork: View {
    let model: MusicModel
    let size: CGFloat

    var body: some View {
        Group {
            if let artwork = model.artwork {
                Image(nsImage: artwork).resizable().scaledToFill()
            } else if let icon = model.deck.track.flatMap({ Self.icon(of: $0.player) }) {
                Image(nsImage: icon).resizable().scaledToFit()
            } else {
                Image(systemName: "music.note").font(.system(size: size * 0.6)).foregroundStyle(.pink)
            }
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: size * 0.2, style: .continuous))
        .accessibilityHidden(true)
    }

    private static func icon(of player: MusicPlayer) -> NSImage? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: player.rawValue).map { NSWorkspace.shared.icon(forFile: $0.path) }
    }
}

/// Baja del notch al empezar una canción.
struct SongLine: View {
    let model: MusicModel

    var body: some View {
        if let track = model.deck.track {
            HStack(spacing: 6) {
                Artwork(model: model, size: 18)
                // El artista, solo si cabe entero: una letra suelta no dice nada.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) {
                        Text(verbatim: track.title)
                        Text(verbatim: track.artist).foregroundStyle(.islandSecondary)
                    }
                    Text(verbatim: track.title)
                }
            }
            .lineLimit(1)
            .padding(.horizontal, 14)
            .accessibilityElement(children: .combine)
        }
    }
}

struct MusicPanel: View {
    let model: MusicModel

    var body: some View {
        if let track = model.deck.track {
            HStack(spacing: 10) {
                Artwork(model: model, size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: track.title).font(DesignTokens.Text.compact)
                    Text(verbatim: track.artist.isEmpty ? track.player.name : track.artist)
                        .font(DesignTokens.Text.detail)
                        .foregroundStyle(.islandSecondary)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                if model.isDenied {
                    PillButton { MusicModel.permissionSettings.map { _ = NSWorkspace.shared.open($0) } } label: { Text("Allow…") }
                        .accessibilityLabel("Allow it in System Settings")
                } else {
                    HStack(spacing: 6) {
                        button(symbol: "backward.fill", label: Text("Previous song"), .previous)
                        if model.deck.isPlaying {
                            button(symbol: "pause.fill", label: Text("Pause"), .toggle)
                        } else {
                            button(symbol: "play.fill", label: Text("Play"), .toggle)
                        }
                        button(symbol: "forward.fill", label: Text("Next song"), .next)
                    }
                }
            }
            .task { await model.recheck() }
        } else {
            // Se ha parado con el panel abierto. Al volver a abrirlo ya no hay tarjeta.
            Text("Nothing playing").font(DesignTokens.Text.body).foregroundStyle(.islandSecondary)
        }
    }

    private func button(symbol: String, label: Text, _ command: MusicRemote.Command) -> some View {
        PillButton { model.press(command) } label: { Image(systemName: symbol).frame(width: 12) }.accessibilityLabel(label)
    }
}

/// En Ajustes, si el usuario dijo que no y luego quiere usar los botones.
struct MusicPermission: View {
    let model: MusicModel

    var body: some View {
        LabeledContent {
            Button("Open System Settings") { MusicModel.permissionSettings.map { _ = NSWorkspace.shared.open($0) } }
        } label: {
            Text("The buttons don’t have permission")
            Text("Turn on Music or Spotify under PetNotch")
        }
        .task { await model.recheck() }
    }
}
