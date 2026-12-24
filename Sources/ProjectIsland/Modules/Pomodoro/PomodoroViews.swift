import SwiftUI

extension Pomodoro.Phase {
    var symbol: String { self == .focus ? "target" : "cup.and.saucer.fill" }
    var color: Color { self == .focus ? .orange : .mint }
    /// Color de lo que viene después: el aviso invita a eso.
    var next: Color { self == .focus ? .mint : .orange }

    var name: String {
        switch self {
        case .focus: String(localized: "Focus time")
        case .shortBreak: String(localized: "Short break")
        case .longBreak: String(localized: "Long break")
        }
    }
}

struct PomodoroIcon: View {
    let phase: Pomodoro.Phase
    var isPaused = false

    var body: some View {
        Image(systemName: isPaused ? "pause.fill" : phase.symbol)
            .foregroundStyle(phase.color)
            .contentTransition(.symbolEffect(.replace))
            .accessibilityLabel(Text(verbatim: phase.name))
    }
}

struct PomodoroWing: View {
    let model: PomodoroModel

    var body: some View {
        ClockText(reading: model.pomodoro.countdown.reading, format: ClockFormat(isPrecise: false))
    }
}

/// Lo que se lee al acabar una fase.
struct PomodoroDone: View {
    let finished: Pomodoro.Phase

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: finished == .focus ? Pomodoro.Phase.shortBreak.symbol : Pomodoro.Phase.focus.symbol)
                .foregroundStyle(finished.next)
                .accessibilityHidden(true)
            if finished == .focus { Text("Well done, take a break") } else { Text("Break’s over") }
        }
        .lineLimit(1)
        .padding(.horizontal, 14)
        .accessibilityElement(children: .combine)
    }
}

struct PomodoroPanel: View {
    let model: PomodoroModel

    var body: some View {
        let pomodoro = model.pomodoro
        HStack(spacing: 10) {
            PomodoroIcon(phase: pomodoro.phase, isPaused: pomodoro.countdown.isPaused)
                .font(.system(size: 17, weight: .medium))
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 1) {
                Group {
                    if pomodoro.isActive {
                        ClockText(reading: pomodoro.countdown.reading, format: ClockFormat(isPrecise: true))
                    } else if pomodoro.isWaiting {
                        Text(verbatim: pomodoro.phase.name)
                    } else {
                        Text("Pomodoro")
                    }
                }
                .font(DesignTokens.Text.title)
                detail
                    .font(DesignTokens.Text.detail)
                    .foregroundStyle(.islandSecondary)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 6) { controls }
        }
    }

    private var detail: Text {
        let pomodoro = model.pomodoro
        if pomodoro.countdown.isPaused { return Text("Paused") }
        if pomodoro.isActive {
            return pomodoro.phase == .focus ? Text("Round \(pomodoro.round) of \(Pomodoro.rounds)") : Text(verbatim: pomodoro.phase.name)
        }
        if pomodoro.isWaiting { return Text(verbatim: "\(pomodoro.phase.minutes) min") }
        return Text("\(Pomodoro.Phase.focus.minutes) min of focus, \(Pomodoro.Phase.shortBreak.minutes) min off")
    }

    @ViewBuilder private var controls: some View {
        let pomodoro = model.pomodoro
        if !pomodoro.isActive {
            PillButton { model.change { $0.start(at: $1) } } label: { Text("Start") }
        } else if pomodoro.isRunning {
            PillButton { model.change { $0.pause(at: $1) } } label: { Image(systemName: "pause.fill").frame(width: 12) }
                .accessibilityLabel("Pause")
        } else {
            PillButton { model.change { $0.resume(at: $1) } } label: { Image(systemName: "play.fill").frame(width: 12) }
                .accessibilityLabel("Resume")
        }
        if pomodoro.isActive || pomodoro.isWaiting {
            PillButton { model.change { $0.skip(at: $1) } } label: { Image(systemName: "forward.end.fill").frame(width: 12) }
                .accessibilityLabel("Skip")
            PillButton { model.change { pomodoro, _ in pomodoro.cancel() } } label: { Image(systemName: "xmark").frame(width: 12) }
                .accessibilityLabel("Stop the pomodoro")
        }
    }
}
