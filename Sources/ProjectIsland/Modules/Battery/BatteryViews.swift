import SwiftUI

extension BatteryReading {
    var isLow: Bool { !isPluggedIn && percent <= (BatteryAlerts.thresholds.max() ?? 0) }

    var symbol: String {
        if isPluggedIn { return "bolt.fill" }
        return switch percent {
        case ...10: "battery.0percent"
        case ...35: "battery.25percent"
        case ...60: "battery.50percent"
        case ...85: "battery.75percent"
        default: "battery.100percent"
        }
    }

    /// El color acompaña al icono y al número: nunca es la única señal.
    var color: Color {
        if isPluggedIn { return .green }
        return isLow ? .red : .white
    }

    var text: String { Percent.text(Double(percent) / 100) }

    var status: String {
        let time = minutesLeft.map(Self.duration)
        if isPluggedIn {
            if percent >= 100 { return String(localized: "Charged") }
            guard isCharging else { return String(localized: "Plugged in, not charging") }
            return time.map { String(localized: "Charging · full in \($0)") } ?? String(localized: "Charging")
        }
        return time.map { String(localized: "On battery · \($0) left") } ?? String(localized: "On battery")
    }

    /// Para el vistazo. `nil` si no se sabe cuánto queda.
    var summary: String? {
        minutesLeft.map(Self.duration).map {
            isPluggedIn ? String(localized: "\(text) · full in \($0)") : String(localized: "\(text) · \($0) left")
        }
    }

    /// "1 h 20 min", "45 min" o "2 h".
    static func duration(minutes: Int) -> String {
        let hours = minutes / 60, rest = minutes % 60
        if hours == 0 { return "\(rest) min" }
        return rest == 0 ? "\(hours) h" : "\(hours) h \(rest) min"
    }
}

struct BatteryIcon: View {
    let model: BatteryModel

    var body: some View {
        Image(systemName: model.reading.symbol)
            .foregroundStyle(model.reading.color)
            .contentTransition(.symbolEffect(.replace))
            .accessibilityLabel(model.reading.isPluggedIn ? "Charger connected" : "Battery")
    }
}

/// El rayo del aviso de cargador. Recibe la luz: se enciende de golpe, suelta una onda y late dos
/// veces. Luego se queda quieto.
struct ChargingBolt: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hits = 0

    private struct Pose {
        var scale = 1.0, tilt = 0.0
        /// De 0, verde y apagado, a 1, blanco y con todo el resplandor.
        var heat = 0.0
        /// La onda, de 0 a 1. Al final ya no se ve.
        var wave = 1.0
    }

    var body: some View {
        Image(systemName: "bolt.fill")
            .keyframeAnimator(initialValue: Pose(), trigger: hits) { bolt, pose in
                bolt
                    .foregroundStyle(Color.green.mix(with: .white, by: pose.heat))
                    .shadow(color: .green.opacity(pose.heat), radius: 7 * pose.heat)
                    .scaleEffect(pose.scale)
                    .rotationEffect(.degrees(pose.tilt))
                    .background {
                        Circle()
                            .stroke(.green, lineWidth: 2 * (1 - pose.wave))
                            .frame(width: 30, height: 30)
                            .scaleEffect(pose.wave)
                            .opacity(1 - pose.wave)
                    }
            } keyframes: { _ in
                // El primer instante no se ve: las alas aún se están abriendo.
                KeyframeTrack(\.scale) {
                    LinearKeyframe(0.4, duration: 0.1)
                    SpringKeyframe(1.6, duration: 0.18, spring: .snappy)
                    SpringKeyframe(1, duration: 0.5, spring: .bouncy(extraBounce: 0.2))
                    CubicKeyframe(1.25, duration: 0.16)
                    CubicKeyframe(1, duration: 0.44)
                    CubicKeyframe(1.15, duration: 0.16)
                    CubicKeyframe(1, duration: 0.5)
                }
                KeyframeTrack(\.tilt) {
                    LinearKeyframe(-18, duration: 0.1)
                    CubicKeyframe(12, duration: 0.16)
                    SpringKeyframe(0, duration: 0.6, spring: .bouncy(extraBounce: 0.25))
                }
                KeyframeTrack(\.heat) {
                    LinearKeyframe(1, duration: 0.24)
                    CubicKeyframe(0, duration: 0.54)
                    CubicKeyframe(0.7, duration: 0.16)
                    CubicKeyframe(0, duration: 0.44)
                    CubicKeyframe(0.45, duration: 0.16)
                    CubicKeyframe(0, duration: 0.5)
                }
                KeyframeTrack(\.wave) {
                    MoveKeyframe(0)
                    LinearKeyframe(0, duration: 0.16)
                    CubicKeyframe(1, duration: 0.5)
                }
            }
            .onAppear { if !reduceMotion { hits += 1 } }
            .accessibilityLabel("Charger connected")
    }
}

struct BatteryPercent: View {
    let model: BatteryModel

    var body: some View {
        Text(model.reading.text)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(model.reading.isLow ? .red : .white)
            .accessibilityLabel(Percent.spoken(Double(model.reading.percent) / 100))
    }
}

struct BatteryGlance: View {
    let model: BatteryModel

    var body: some View {
        HStack(spacing: 5) {
            BatteryIcon(model: model)
            if let summary = model.reading.summary {
                Text(summary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .foregroundStyle(model.reading.isLow ? .red : .white)
            } else {
                BatteryPercent(model: model)
            }
        }
    }
}

struct BatteryPanel: View {
    let model: BatteryModel

    var body: some View {
        HStack(spacing: 10) {
            BatteryIcon(model: model)
                .font(.system(size: 17, weight: .medium))
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 1) {
                BatteryPercent(model: model).font(DesignTokens.Text.title)
                Text(model.reading.status)
                    .font(DesignTokens.Text.detail)
                    .foregroundStyle(.islandSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}
