import SwiftUI

struct TimerIcon: View {
    let model: TimerModel
    var isDone = false

    var body: some View {
        let clocks = model.clocks
        let isPaused = clocks.countdown.isPaused || clocks.stopwatch.isPaused
        Image(systemName: isDone ? "bell.fill" : isPaused ? "pause.fill" : clocks.isStopwatch ? "stopwatch" : "timer")
            .foregroundStyle(isDone ? .yellow : .orange)
            .contentTransition(.symbolEffect(.replace))
            .accessibilityLabel(isPaused ? "Timer paused" : clocks.isStopwatch ? "Stopwatch" : "Timer")
    }
}

/// Lo que falta, o lo que lleva el cronómetro.
struct TimerText: View {
    let model: TimerModel
    let isPrecise: Bool

    var body: some View {
        let clocks = model.clocks
        ClockText(
            reading: clocks.isStopwatch ? clocks.stopwatch.reading : clocks.countdown.reading,
            format: ClockFormat(counts: clocks.isStopwatch ? .up : .down, isPrecise: isPrecise)
        )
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
        let clocks = model.clocks
        HStack(spacing: 10) {
            TimerIcon(model: model)
                .font(.system(size: 17, weight: .medium))
                .frame(width: 28, height: 28)
            switch (clocks.countdown.state, clocks.stopwatch.state) {
            case (.idle, .idle):
                HStack(spacing: 5) {
                    ForEach(Self.presets, id: \.self) { minutes in
                        PillButton(padding: 4) { model.change { $0.countdown.start(for: .seconds(minutes * 60), at: $1) } } label: {
                            Text(verbatim: "\(minutes) min").frame(maxWidth: .infinity)
                        }
                        .accessibilityLabel("Start a \(minutes)-minute timer")
                    }
                    PillButton { model.change { $0.stopwatch.start(at: $1) } } label: { Image(systemName: "stopwatch").frame(width: 12) }
                        .accessibilityLabel("Start the stopwatch")
                }
            case (.running, _):
                time { Text("Ends at \(endTime)") }
                HStack(spacing: 6) {
                    addButton
                    pauseButton { $0.countdown.pause(at: $1) }
                    cancelButton
                }
            case (.paused, _):
                time { Text("Paused") }
                HStack(spacing: 6) {
                    addButton
                    resumeButton { $0.countdown.resume(at: $1) }
                    cancelButton
                }
            case (.idle, .running):
                time { Text("Stopwatch") }
                HStack(spacing: 6) {
                    pauseButton { $0.stopwatch.pause(at: $1) }
                    cancelButton
                }
            case (.idle, .paused):
                time { Text("Paused") }
                HStack(spacing: 6) {
                    resumeButton { $0.stopwatch.resume(at: $1) }
                    cancelButton
                }
            }
        }
    }

    private var endTime: String {
        (Date.now + model.clocks.countdown.left(at: .now) / Duration.seconds(1)).formatted(date: .omitted, time: .shortened)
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

    private var addButton: some View {
        PillButton { model.change { $0.countdown.add(.seconds(300), at: $1) } } label: { Text(verbatim: "+5 min") }
            .accessibilityLabel("Add 5 minutes")
    }

    private func pauseButton(_ pause: @escaping TimerModel.Change) -> some View {
        PillButton { model.change(pause) } label: { Image(systemName: "pause.fill").frame(width: 12) }
            .accessibilityLabel("Pause")
    }

    private func resumeButton(_ resume: @escaping TimerModel.Change) -> some View {
        PillButton { model.change(resume) } label: { Image(systemName: "play.fill").frame(width: 12) }
            .accessibilityLabel("Resume")
    }

    private var cancelButton: some View {
        PillButton { model.change { clocks, _ in clocks.cancel() } } label: { Image(systemName: "xmark").frame(width: 12) }
            .accessibilityLabel("Cancel timer")
    }
}
