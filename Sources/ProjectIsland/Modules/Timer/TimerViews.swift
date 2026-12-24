import SwiftUI

/// Lo que falta. Se despierta solo cuando cambia el texto, y solo mientras está a la vista.
///
/// `TimelineView` con esos mismos instantes despertaba 20 veces por segundo: un 1,1 % de CPU.
struct TimerText: View {
    let model: TimerModel
    let isPrecise: Bool
    /// Cambia para volver a escribir el texto.
    @State private var tick = 0

    var body: some View {
        let format = CountdownFormat(isPrecise: isPrecise)
        // Leerlo es lo que hace que la vista se rehaga.
        let _ = tick
        Text(verbatim: format.text(model.countdown.left(at: .now) / .seconds(1)))
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
            .task(id: model.countdown.end) {
                guard let end = model.countdown.end else { return }
                while let next = format.nextChange(after: (end - .now) / .seconds(1)) {
                    try? await Task.sleep(until: end - .seconds(next), tolerance: .milliseconds(20), clock: .continuous)
                    guard !Task.isCancelled else { return }
                    self.tick &+= 1
                }
            }
    }
}

struct TimerIcon: View {
    let model: TimerModel
    var isDone = false

    private var isPaused: Bool {
        if case .paused = model.countdown.state { true } else { false }
    }

    var body: some View {
        Image(systemName: isDone ? "bell.fill" : isPaused ? "pause.fill" : "timer")
            .foregroundStyle(isDone ? .yellow : .orange)
            .contentTransition(.symbolEffect(.replace))
            .accessibilityLabel(isPaused ? "Timer paused" : "Timer")
    }
}

struct TimerWing: View {
    let model: TimerModel
    let isDone: Bool

    var body: some View {
        if isDone {
            Text("Done").lineLimit(1).fixedSize()
        } else {
            TimerText(model: model, isPrecise: false)
        }
    }
}

struct TimerPanel: View {
    let model: TimerModel

    private static let presets = [5, 10, 25, 45]

    var body: some View {
        HStack(spacing: 10) {
            TimerIcon(model: model)
                .font(.system(size: 17, weight: .medium))
                .frame(width: 28, height: 28)
            switch model.countdown.state {
            case .idle:
                HStack(spacing: 6) {
                    ForEach(Self.presets, id: \.self) { minutes in
                        TimerButton { model.change { $0.start(for: .seconds(minutes * 60), at: $1) } } label: {
                            Text(verbatim: "\(minutes) min").frame(maxWidth: .infinity)
                        }
                        .accessibilityLabel("Start a \(minutes)-minute timer")
                    }
                }
            case .running:
                time { Text("Ends at \(endTime)") }
                controls(symbol: "pause.fill", label: Text("Pause")) { $0.pause(at: $1) }
            case .paused:
                time { Text("Paused") }
                controls(symbol: "play.fill", label: Text("Resume")) { $0.resume(at: $1) }
            }
        }
    }

    private var endTime: String {
        (Date.now + model.countdown.left(at: .now) / .seconds(1)).formatted(date: .omitted, time: .shortened)
    }

    private func time(@ViewBuilder detail: () -> Text) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            TimerText(model: model, isPrecise: true).font(DesignTokens.Text.title)
            detail()
                .font(DesignTokens.Text.detail)
                .foregroundStyle(.islandSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func controls(
        symbol: String, label: Text, toggle: @escaping (inout Countdown, Countdown.Instant) -> Void
    ) -> some View {
        HStack(spacing: 6) {
            TimerButton { model.change { $0.add(.seconds(300), at: $1) } } label: { Text(verbatim: "+5 min") }
                .accessibilityLabel("Add 5 minutes")
            TimerButton { model.change(toggle) } label: { Image(systemName: symbol).frame(width: 12) }
                .accessibilityLabel(label)
            TimerButton { model.change { countdown, _ in countdown.cancel() } } label: { Image(systemName: "xmark").frame(width: 12) }
                .accessibilityLabel("Cancel timer")
        }
    }
}

/// Botón de 28 puntos de alto. Propio, porque los del sistema se ven apagados en esta ventana.
private struct TimerButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: Label

    var body: some View {
        Button(action: action) {
            label
                .font(DesignTokens.Text.compact)
                .monospacedDigit()
                .lineLimit(1)
                .padding(.horizontal, 9)
                .frame(height: 28)
                .background(DesignTokens.controlFill, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}
