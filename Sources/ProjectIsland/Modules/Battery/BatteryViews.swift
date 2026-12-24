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
