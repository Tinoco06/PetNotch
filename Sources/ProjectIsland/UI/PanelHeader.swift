import SwiftUI

/// Páginas del panel abierto. Las mismas y en el mismo orden que en Windows.
enum PanelPage: CaseIterable {
    case now, focus, calendar

    var symbol: String {
        switch self {
        case .now: "house.fill"
        case .focus: "target"
        case .calendar: "calendar"
        }
    }

    var name: String {
        switch self {
        case .now: String(localized: "Now")
        case .focus: String(localized: "Focus")
        case .calendar: String(localized: "Calendar")
        }
    }
}

/// Aprovecha el hueco a los lados del notch: a la izquierda, las páginas; a la derecha, lo que vale
/// para todas.
struct PanelHeader: View {
    let model: IslandModel

    var body: some View {
        HStack(spacing: 2) {
            // Con una sola página no hay nada que elegir.
            if model.pages.count > 1 {
                ForEach(model.pages, id: \.self) { page in
                    button(symbol: page.symbol, label: page.name, isOn: page == model.page) { model.onPage(page) }
                }
            }
            Spacer(minLength: model.notch.width)
            let moon = model.isFocusMode ? "moon.fill" : "moon"
            button(symbol: moon, label: String(localized: "Focus mode"), isOn: model.isFocusMode, tint: .indigo, action: model.onFocusMode)
            button(symbol: "gearshape.fill", label: String(localized: "Settings…"), isOn: false, action: model.onSettings)
        }
        .frame(height: model.notch.height)
    }

    private func button(
        symbol: String, label: String, isOn: Bool, tint: Color? = nil, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.islandSecondary))
                .frame(width: 26, height: min(24, model.notch.height - 4))
                .background(isOn ? AnyShapeStyle(tint ?? DesignTokens.controlFill) : AnyShapeStyle(.clear), in: .capsule)
                // Toda la altura de la franja: el cursor llega pegado al borde de la pantalla.
                .frame(height: model.notch.height)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
