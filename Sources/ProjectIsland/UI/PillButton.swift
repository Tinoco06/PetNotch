import SwiftUI

/// Botón de 28 puntos de alto. Propio, porque los del sistema se ven apagados en esta ventana.
struct PillButton<Label: View>: View {
    var padding: CGFloat = 9
    let action: () -> Void
    @ViewBuilder let label: Label

    var body: some View {
        Button(action: action) {
            label
                .font(DesignTokens.Text.compact)
                .monospacedDigit()
                .lineLimit(1)
                .padding(.horizontal, padding)
                .frame(height: 28)
                .background(DesignTokens.controlFill, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}
