import SwiftUI

extension VolumeReading {
    var symbol: String { isMuted ? "speaker.slash.fill" : "speaker.wave.3.fill" }
    var text: String { isMuted ? "Silencio" : Percent.text(level) }
}

struct VolumeIcon: View {
    let model: VolumeModel

    var body: some View {
        let reading = model.reading ?? VolumeReading(level: 0, isMuted: true)
        Image(systemName: reading.symbol, variableValue: reading.level)
            .contentTransition(.symbolEffect(.replace))
            .accessibilityLabel(reading.isMuted ? "Silencio" : "Volumen")
            .accessibilityValue(Percent.spoken(reading.level))
    }
}

struct VolumeBar: View {
    let model: VolumeModel

    var body: some View {
        if let reading = model.reading {
            if reading.isMuted {
                Text(reading.text).lineLimit(1).fixedSize()
            } else {
                LevelBar(level: reading.level).frame(width: 42, height: 5)
            }
        }
    }
}

struct VolumeGlance: View {
    let model: VolumeModel

    var body: some View {
        if let reading = model.reading {
            Label(reading.text, systemImage: reading.symbol)
                .monospacedDigit()
        }
    }
}

struct VolumePanel: View {
    let model: VolumeModel

    var body: some View {
        if let reading = model.reading {
            HStack(spacing: 10) {
                Button { model.setMuted(!reading.isMuted) } label: {
                    VolumeIcon(model: model)
                        .font(.system(size: 15, weight: .medium))
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(reading.isMuted ? "Activar el sonido" : "Silenciar")

                VStack(alignment: .leading, spacing: 5) {
                    Text(model.device)
                        .font(DesignTokens.Text.detail)
                        .foregroundStyle(.islandSecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    LevelSlider(level: reading.level, isDimmed: reading.isMuted, onChange: model.setLevel)
                }
                Text(Percent.text(reading.level))
                    .font(DesignTokens.Text.compact)
                    .monospacedDigit()
                    .frame(width: 42, alignment: .trailing)
                    .accessibilityHidden(true)
            }
        } else {
            Text(model.device.isEmpty ? "No hay salida de audio" : "\(model.device) no permite ajustar el volumen")
                .font(DesignTokens.Text.body)
                .foregroundStyle(.islandSecondary)
        }
    }
}

/// Barra de nivel, solo para leer.
struct LevelBar: View {
    let level: Double

    var body: some View {
        GeometryReader { proxy in
            Capsule().fill(.white.opacity(0.25))
            Capsule().fill(.white)
                // Nunca más estrecha que alta: dejaría de parecer una barra.
                .frame(width: level > 0 ? max(proxy.size.height, proxy.size.width * level) : 0)
        }
        .animation(.easeOut(duration: 0.12), value: level)
        .accessibilityHidden(true)
    }
}

/// Barra de nivel que se arrastra. Propia, porque los controles del sistema se ven apagados en
/// una ventana que nunca es la principal.
struct LevelSlider: View {
    let level: Double
    let isDimmed: Bool
    let onChange: (Double) -> Void

    var body: some View {
        GeometryReader { proxy in
            LevelBar(level: level)
                .frame(height: 6)
                .frame(maxHeight: .infinity)
                // 28 pt de alto, más de lo que ocupa. A los lados facilita llegar a los extremos.
                .contentShape(Rectangle().inset(by: -6))
                .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                    onChange(min(max(drag.location.x / proxy.size.width, 0), 1))
                })
        }
        .frame(height: 16)
        .opacity(isDimmed ? 0.4 : 1)
        .accessibilityElement()
        .accessibilityLabel("Volumen")
        .accessibilityValue(Percent.spoken(level))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onChange(min(level + 0.0625, 1))
            case .decrement: onChange(max(level - 0.0625, 0))
            @unknown default: break
            }
        }
    }
}
