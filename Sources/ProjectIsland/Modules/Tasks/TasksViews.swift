import SwiftUI

extension TaskNotice.Kind {
    var symbol: String {
        switch self {
        case .done: "checkmark.circle.fill"
        case .failed: "xmark.octagon.fill"
        case .waiting: "hand.raised.fill"
        }
    }

    var color: Color {
        switch self {
        case .done: .green
        case .failed: .red
        case .waiting: .orange
        }
    }

    /// Va detrás del nombre de la tarea.
    var text: String {
        switch self {
        case .done: String(localized: "is done")
        case .failed: String(localized: "failed")
        case .waiting: String(localized: "needs you")
        }
    }
}

/// "PetNotch ha terminado". Si no cabe, se recorta el nombre, no lo que ha pasado.
struct TaskLine: View {
    let notice: TaskNotice?

    var body: some View {
        if let notice {
            HStack(spacing: 5) {
                Image(systemName: notice.kind.symbol)
                    .foregroundStyle(notice.kind.color)
                    .accessibilityHidden(true)
                Text(verbatim: notice.name).truncationMode(.middle)
                Text(verbatim: notice.kind.text).fixedSize().foregroundStyle(notice.kind.color)
            }
            .lineLimit(1)
            .padding(.horizontal, 14)
            .accessibilityElement(children: .combine)
        }
    }
}

struct TasksPanel: View {
    let model: TasksModel

    var body: some View {
        HStack(spacing: 10) {
            if let entry = model.inbox.entries.first {
                Image(systemName: entry.notice.kind.symbol)
                    .foregroundStyle(entry.notice.kind.color)
                    .font(.system(size: 17, weight: .medium))
                    .frame(width: 28, height: 28)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text(verbatim: entry.notice.name).truncationMode(.middle)
                        Text(verbatim: entry.notice.kind.text).fixedSize()
                    }
                    .font(DesignTokens.Text.compact)
                    Text(verbatim: detail(of: entry))
                        .font(DesignTokens.Text.detail)
                        .foregroundStyle(.islandSecondary)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                if let app = entry.notice.app {
                    PillButton { model.open(app) } label: { Text("Go") }
                }
                PillButton { model.inbox.clear() } label: { Image(systemName: "xmark").frame(width: 12) }
                    .accessibilityLabel("Clear alerts")
            } else {
                Text("No alerts")
                    .font(DesignTokens.Text.body)
                    .foregroundStyle(.islandSecondary)
            }
        }
    }

    /// "Hace 3 min · 2 más". Se calcula al abrir el panel: no se actualiza solo.
    private func detail(of entry: TaskInbox.Entry) -> String {
        let minutes = Int((ContinuousClock.now - entry.date) / Duration.seconds(60)), others = model.inbox.entries.count - 1
        let age = switch minutes {
        case ..<1: String(localized: "Just now")
        case ..<60: String(localized: "\(minutes) min ago")
        default: String(localized: "\(minutes / 60) h ago")
        }
        return others > 0 ? String(localized: "\(age) · \(others) more") : age
    }
}
