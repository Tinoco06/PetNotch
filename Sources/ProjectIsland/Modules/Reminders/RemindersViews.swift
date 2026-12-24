import SwiftUI

extension Reminder {
    /// "Today, 10:42 PM", "Tomorrow, 9:00 AM" o "Mon, Dec 28, 5:00 PM", y si se repite.
    var when: String {
        let date = date(), calendar = Calendar.wall
        let time = date.formatted(date: .omitted, time: .shortened)
        let day = calendar.isDateInToday(date) ? String(localized: "Today")
            : calendar.isDateInTomorrow(date) ? String(localized: "Tomorrow")
            : date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        let moment = "\(day), \(time)"
        return repetition == .once ? moment : "\(moment) · \(repetition.name)"
    }
}

extension Reminder.Repetition {
    var name: String {
        switch self {
        case .once: String(localized: "once")
        case .daily: String(localized: "every day")
        case .weekdays: String(localized: "on weekdays")
        case .weekly: String(localized: "every week")
        }
    }
}

/// Lo que baja del notch a su hora.
struct ReminderLine: View {
    let list: ReminderList

    var body: some View {
        if let reminder = list.rung.first {
            HStack(spacing: 6) {
                Image(systemName: "bell.fill").foregroundStyle(.yellow).accessibilityHidden(true)
                Text(verbatim: reminder.text).truncationMode(.tail)
                if list.rung.count > 1 {
                    Text(verbatim: "+\(list.rung.count - 1)").fixedSize().foregroundStyle(.islandSecondary)
                }
            }
            .lineLimit(1)
            .padding(.horizontal, 14)
            .accessibilityElement(children: .combine)
        }
    }
}

struct RemindersPanel: View {
    let model: RemindersModel

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: model.list.rung.isEmpty || model.isEditing ? "bell" : "bell.badge.fill")
                .foregroundStyle(.yellow)
                .font(.system(size: 17, weight: .medium))
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)
            if model.isEditing {
                ReminderEditor(model: model)
            } else if let rung = model.list.rung.first {
                text(rung.text, detail: detail(of: rung, others: model.list.rung.count - 1))
                HStack(spacing: 6) {
                    PillButton { model.change { $0.snooze(rung.id, until: .now + 600) } } label: { Text(verbatim: "+10 min") }
                        .accessibilityLabel("Remind me in 10 minutes")
                    PillButton { model.change { $0.finish(rung.id) } } label: { Image(systemName: "checkmark").frame(width: 12) }
                        .accessibilityLabel("Mark as done")
                }
            } else if let next = model.list.upcoming.first {
                text(next.text, detail: detail(of: next, others: model.list.upcoming.count - 1))
                HStack(spacing: 6) {
                    if !model.list.isFull {
                        PillButton { model.edit(true) } label: { Image(systemName: "plus").frame(width: 12) }
                            .accessibilityLabel("New reminder")
                    }
                    PillButton { model.change { $0.remove(next.id) } } label: { Image(systemName: "xmark").frame(width: 12) }
                        .accessibilityLabel("Delete reminder")
                }
            } else {
                // Parece un campo de texto, que es lo que será al pulsarlo.
                Button { model.edit(true) } label: {
                    Text("Remind me to…")
                        .font(DesignTokens.Text.body)
                        .foregroundStyle(.islandSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .background(DesignTokens.controlFill, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("New reminder")
            }
        }
    }

    private func detail(of reminder: Reminder, others: Int) -> String {
        others > 0 ? String(localized: "\(reminder.when) · \(others) more") : reminder.when
    }

    private func text(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: title).font(DesignTokens.Text.compact)
            Text(verbatim: detail).font(DesignTokens.Text.detail).foregroundStyle(.islandSecondary)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// El campo donde se escribe, y debajo lo que se ha entendido. Sin hora, ofrece tres.
private struct ReminderEditor: View {
    @Bindable var model: RemindersModel
    @FocusState private var isFocused: Bool

    var body: some View {
        let phrase = ReminderPhrase(model.draft, now: .now)
        // Como quedaría: si es entre semana y cae en domingo, dirá el lunes.
        let reminder = phrase.date.map { Reminder(text: phrase.text, date: $0, repetition: phrase.repetition) }
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                TextField(text: $model.draft, prompt: Text("Call Ana tomorrow at 9").foregroundStyle(.islandSecondary)) {
                    Text("New reminder")
                }
                .textFieldStyle(.plain)
                .labelsHidden()
                .font(DesignTokens.Text.body)
                .focused($isFocused)
                .onSubmit { model.submit() }
                .onExitCommand { model.edit(false) }
                Button { model.edit(false) } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.islandSecondary).contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancel")
            }
            .frame(height: 18)
            if let reminder {
                Button { model.submit() } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "return")
                        Text(verbatim: reminder.when)
                    }
                    .font(DesignTokens.Text.detail.weight(.semibold))
                    .foregroundStyle(.yellow)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .frame(height: 20)
            } else {
                HStack(spacing: 5) {
                    ForEach(Self.choices, id: \.name) { choice in
                        Button { model.submit(at: choice.date) } label: {
                            Text(verbatim: choice.name)
                                .font(DesignTokens.Text.detail.weight(.semibold))
                                .padding(.horizontal, 8)
                                .frame(height: 20)
                                .background(DesignTokens.controlFill, in: .capsule)
                                .contentShape(.capsule)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .lineLimit(1)
        .onAppear { isFocused = true }
    }

    private static var choices: [(name: String, date: Date)] {
        let calendar = Calendar.wall
        let morning = calendar.nextDate(after: .now, matching: DateComponents(hour: 9), matchingPolicy: .nextTime)
        // De madrugada, "mañana a las 9" sigue siendo el día siguiente.
        let tomorrow = morning.flatMap { calendar.isDateInToday($0) ? calendar.date(byAdding: .day, value: 1, to: $0) : $0 }
        return [
            (String(localized: "In 10 min"), .now + 600), (String(localized: "In 1 h"), .now + 3600),
            (String(localized: "Tomorrow at 9"), tomorrow ?? .now + 86_400),
        ]
    }
}

/// Todos, para poder borrar cualquiera.
struct ReminderOptions: View {
    let model: RemindersModel

    var body: some View {
        if model.list.upcoming.isEmpty {
            Text("No reminders yet. Write them in the notch.").foregroundStyle(.secondary)
        } else {
            ForEach(model.list.upcoming.prefix(Self.visible)) { reminder in
                LabeledContent {
                    Button { model.change { $0.remove(reminder.id) } } label: { Image(systemName: "trash") }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Delete reminder")
                } label: {
                    Text(verbatim: reminder.text)
                    Text(verbatim: reminder.when)
                }
            }
            if model.list.upcoming.count > Self.visible {
                Text("And \(model.list.upcoming.count - Self.visible) more").foregroundStyle(.secondary)
            }
        }
    }

    /// Los siguientes. La ventana de Ajustes crece con ellos, y tiene que caber en la pantalla.
    private static let visible = 6
}
