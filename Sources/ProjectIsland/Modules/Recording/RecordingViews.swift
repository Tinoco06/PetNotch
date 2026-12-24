import SwiftUI

struct RecordingIcon: View {
    var body: some View {
        Image(systemName: "record.circle")
            .foregroundStyle(.red)
            .accessibilityLabel("Screen recording")
    }
}

/// El tiempo que lleva.
struct RecordingWing: View {
    let session: RecordingSession

    var body: some View {
        if case .recording(let start) = session.state {
            ClockText(reading: .since(start), format: ClockFormat(counts: .up, isPrecise: false))
        } else {
            Image(systemName: "ellipsis")
                .accessibilityLabel("Saving…")
        }
    }
}

/// Baja del notch al terminar.
struct RecordingLine: View {
    let session: RecordingSession

    var body: some View {
        HStack(spacing: 5) {
            if session.hasFailed {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red).accessibilityHidden(true)
                Text("Recording failed")
            } else if let last = session.last {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityHidden(true)
                Text("Recording saved")
                Text(verbatim: last.lengthText).monospacedDigit().foregroundStyle(.islandSecondary)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, 14)
        .accessibilityElement(children: .combine)
    }
}

struct RecordingPanel: View {
    let model: RecordingModel

    var body: some View {
        let session = model.session, sound = model.sound
        HStack(spacing: 10) {
            RecordingIcon()
                .font(.system(size: 17, weight: .medium))
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 1) {
                switch session.state {
                case .idle: Text("Screen recording").font(DesignTokens.Text.compact)
                case .recording(let start):
                    ClockText(reading: .since(start), format: ClockFormat(counts: .up, isPrecise: true)).font(DesignTokens.Text.title)
                case .saving: Text("Saving…").font(DesignTokens.Text.compact)
                }
                detail.font(DesignTokens.Text.detail).foregroundStyle(.islandSecondary)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 6) {
                switch session.state {
                case .idle:
                    round(symbol: sound.mac ? "speaker.wave.2.fill" : "speaker.slash.fill", isOn: sound.mac) { model.setMacSound(!sound.mac) }
                        .accessibilityLabel("Record the Mac’s sound")
                    round(symbol: sound.voice ? "mic.fill" : "mic.slash.fill", isOn: sound.voice) { model.setVoice(!sound.voice) }
                        .accessibilityLabel("Record your voice")
                    if let last = session.last {
                        round(symbol: "folder.fill") { model.reveal(last.file) }
                            .accessibilityLabel("Show in Finder")
                    }
                    PillButton { model.press() } label: { Text("Record") }
                case .recording:
                    PillButton { model.press() } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "stop.fill").foregroundStyle(.red)
                            Text("Stop")
                        }
                    }
                case .saving: EmptyView()
                }
            }
            // Si falta sitio, se recorta el texto y no el botón de grabar.
            .fixedSize()
        }
    }

    private var detail: Text {
        let session = model.session
        if session.state == .idle, session.hasFailed { return Text("Recording failed") }
        if session.state == .idle, let last = session.last { return Text("Saved · \(last.lengthText)") }
        return switch (model.sound.mac, model.sound.voice) {
        case (true, true): Text("Sound and your voice")
        case (true, false): Text("With the Mac’s sound")
        case (false, true): Text("With your voice")
        case (false, false): Text("Without sound")
        }
    }

    /// - Parameter isOn: `nil` si no es un interruptor.
    private func round(symbol: String, isOn: Bool? = nil, action: @escaping () -> Void) -> some View {
        PillButton(padding: 6, action: action) {
            Image(systemName: symbol)
                .foregroundStyle(isOn == false ? AnyShapeStyle(.islandSecondary) : AnyShapeStyle(.white))
                .frame(width: 16)
        }
        .accessibilityAddTraits(isOn == true ? .isSelected : [])
    }
}
