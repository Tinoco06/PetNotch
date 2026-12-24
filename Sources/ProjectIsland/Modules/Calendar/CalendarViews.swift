import SwiftUI

struct CalendarPanel: View {
    let model: CalendarModel
    var calendar = Calendar.current
    var today = Date.now
    /// Meses desde el actual. Al cerrar el panel se olvida.
    @State private var offset = 0

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            month
            VStack(alignment: .leading, spacing: 6) {
                date
                if model.clocks.isEmpty {
                    Text("Add cities in Settings to see their time here")
                        .font(DesignTokens.Text.detail)
                        .foregroundStyle(.islandSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    WorldClocks(clocks: model.clocks)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Mes

    private static let cell = CGSize(width: 24, height: 19)

    private var month: some View {
        let shown = calendar.date(byAdding: .month, value: offset, to: today) ?? today
        let grid = MonthGrid(containing: shown, calendar: calendar)
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                arrow(symbol: "chevron.left", label: Text("Previous month")) { offset -= 1 }
                Text(verbatim: grid.title).font(DesignTokens.Text.compact).frame(maxWidth: .infinity)
                arrow(symbol: "chevron.right", label: Text("Next month")) { offset += 1 }
            }
            .frame(height: 22)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(Self.cell.width), spacing: 0), count: 7), spacing: 0) {
                ForEach(grid.weekdays.indices, id: \.self) { i in
                    Text(verbatim: grid.weekdays[i])
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.islandSecondary)
                        .frame(height: 15)
                }
                ForEach(grid.days) { day in
                    let isToday = calendar.isDate(day.id, inSameDayAs: today)
                    Text(verbatim: "\(day.number)")
                        .font(.system(size: 11, weight: isToday ? .bold : .regular))
                        .monospacedDigit()
                        .foregroundStyle(day.isWeekend && !isToday ? AnyShapeStyle(.islandSecondary) : AnyShapeStyle(.white))
                        .opacity(day.isInMonth ? 1 : 0.35)
                        .frame(width: Self.cell.width, height: Self.cell.height)
                        .background { if isToday { Circle().fill(.red).frame(width: 18, height: 18) } }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "\(grid.title). \(today.formatted(date: .complete, time: .omitted))"))
        }
        .frame(width: Self.cell.width * 7)
    }

    private func arrow(symbol: String, label: Text, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.islandSecondary)
                .frame(width: Self.cell.width, height: 22)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: Hoy

    private var date: some View {
        Button { offset = 0 } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text(today, format: .dateTime.weekday(.wide))
                    .font(DesignTokens.Text.detail)
                    .foregroundStyle(.red)
                Text(today, format: .dateTime.month(.abbreviated).day())
                    .font(DesignTokens.Text.title)
            }
            .lineLimit(1)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Back to today")
    }
}

/// Se actualiza al cambiar el minuto, y solo mientras está a la vista.
private struct WorldClocks: View {
    let clocks: [WorldClock]
    @State private var now = Date.now

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(clocks) { clock in
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(verbatim: clock.city()).font(.system(size: 11, weight: .semibold))
                        Text(verbatim: clock.difference(at: now)).font(.system(size: 9)).foregroundStyle(.islandSecondary)
                    }
                    Spacer(minLength: 0)
                    Text(verbatim: clock.time(at: now)).font(DesignTokens.Text.compact).monospacedDigit().fixedSize()
                }
                .lineLimit(1)
                .accessibilityElement(children: .combine)
            }
        }
        .task {
            while let next = Calendar.wall.nextDate(after: .now, matching: DateComponents(second: 0), matchingPolicy: .nextTime) {
                try? await Task.sleep(for: .seconds(next.timeIntervalSinceNow), tolerance: .milliseconds(50))
                guard !Task.isCancelled else { return }
                now = .now
            }
        }
    }
}

struct CalendarOptions: View {
    let model: CalendarModel

    var body: some View {
        ForEach(model.clocks) { clock in
            LabeledContent {
                Button { model.remove(clock.id) } label: { Image(systemName: "trash") }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Remove city")
            } label: {
                Text(verbatim: clock.city())
                Text(verbatim: clock.difference(at: .now))
            }
        }
        if model.clocks.count < WorldClock.limit {
            Menu("Add a city") {
                ForEach(WorldClock.regions, id: \.name) { region in
                    Menu(region.name) {
                        ForEach(region.clocks, id: \.id) { clock in
                            Button(clock.city) { model.add(clock.id) }
                        }
                    }
                }
            }
            .fixedSize()
        }
    }
}
