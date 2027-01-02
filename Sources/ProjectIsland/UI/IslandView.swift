import IslandCore
import SwiftUI

/// Contenido de la ventana de la isla. La forma cambia de tamaño dentro de una ventana fija.
struct IslandView: View {
    let model: IslandModel
    var showsGuides = DebugOptions.notchGuides

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            IslandBody(model: model, fill: showsGuides ? .red : .black)
                // Con Reducir movimiento, cada fase es una vista distinta: se funden en vez de crecer.
                .id(reduceMotion ? model.phase : .hidden)
                .transition(.opacity)
            if showsGuides {
                // Un punto justo por fuera del notch calculado.
                Rectangle().strokeBorder(.green, lineWidth: 1).padding(-1)
                    .frame(width: model.notch.width, height: model.notch.height)
                    .offset(x: model.notch.minX, y: model.notch.minY)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct IslandBody: View {
    let model: IslandModel
    let fill: Color

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let layout = model.layout
        let shape = IslandShape(topRadius: layout.topRadius, bottomRadius: layout.bottomRadius)

        shape
            .fill(fill)
            // La primera fila de una forma con curvas no recibe clics, y el cursor suele acabar
            // ahí. La de un rectángulo sí.
            .background(alignment: .top) { fill.frame(height: 1).padding(.horizontal, layout.topRadius) }
            .shadow(color: .black.opacity(shadowOpacity), radius: 10, y: 4)
            .shadow(color: model.tint?.opacity(DesignTokens.tintGlow.opacity) ?? .clear, radius: DesignTokens.tintGlow.radius)
            .overlay { outline }
            .overlay(alignment: .top) {
                IslandContentView(model: model)
                    .clipShape(shape)
                    .environment(\.colorScheme, .dark)
            }
            .frame(width: layout.frame.width + layout.topRadius * 2, height: layout.frame.height)
            .contentShape(Rectangle())
            .onTapGesture(perform: model.onClick)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(verbatim: "PetNotch"))
            .accessibilityAction(named: model.phase == .expanded ? Text("Close") : Text("Open")) {
                model.phase == .expanded ? model.onDismiss() : model.onOpen()
            }
            .offset(x: layout.frame.minX - layout.topRadius, y: layout.frame.minY)
    }

    private var isVisible: Bool { model.phase == .compact || model.phase.isOpen }

    /// Solo abierta: en las alas, una sombra delataría el notch.
    private var shadowOpacity: Double {
        guard model.phase.isOpen else { return 0 }
        return colorScheme == .dark ? 0.3 : 0.45
    }

    /// Separa la isla de fondos negros.
    @ViewBuilder private var outline: some View {
        let shape = IslandShape(
            topRadius: model.layout.topRadius, bottomRadius: model.layout.bottomRadius, isOutline: true
        )
        if let tint = model.tint {
            // Nace transparente: junto al borde de la pantalla dibujaría la silueta del notch.
            shape.stroke(LinearGradient(colors: [tint.opacity(0), tint], startPoint: .top, endPoint: .bottom), lineWidth: DesignTokens.tintWidth)
        } else if contrast == .increased {
            shape.stroke(.white.opacity(isVisible ? 0.4 : 0), lineWidth: 1)
        } else if colorScheme == .dark {
            shape.stroke(.white.opacity(isVisible ? 0.12 : 0), lineWidth: 0.5)
        }
    }
}

private struct IslandContentView: View {
    let model: IslandModel

    var body: some View {
        ZStack(alignment: .top) {
            switch model.content {
            case .empty:
                EmptyView()
            case .compact(let id, let view):
                compact(view)
                    .id(id)
                    .transition(.islandContent)
            case .peek(let items, let compact):
                VStack(spacing: 0) {
                    if let compact {
                        self.compact(compact)
                    } else {
                        Color.clear.frame(height: model.notch.height)
                    }
                    HStack(spacing: 14) {
                        ForEach(items) { $0.view }
                    }
                    .font(DesignTokens.Text.compact)
                    .frame(height: DesignTokens.island.peekDrop)
                    .offset(x: notchOffset)
                }
                .transition(.islandContent)
            case .expanded(let items):
                VStack(spacing: DesignTokens.cardSpacing) {
                    ForEach(items) { item in
                        item.view
                            .frame(maxWidth: .infinity)
                            .frame(height: DesignTokens.cardHeight(rows: item.rows, of: items.rows, below: model.notch.height))
                            .padding(.horizontal, 12)
                            .islandCard()
                    }
                }
                .padding(.horizontal, DesignTokens.panelPadding + model.layout.topRadius)
                .padding(.top, model.notch.height + DesignTokens.panelTop)
                .padding(.bottom, DesignTokens.panelPadding)
                .frame(height: DesignTokens.expandedHeight(rows: items.rows))
                // Cada página es otro contenido: se funden, y la cabecera no se mueve.
                .id(model.page)
                .transition(.islandContent)
                PanelHeader(model: model)
                    .padding(.horizontal, DesignTokens.panelPadding + model.layout.topRadius)
                    .transition(.islandContent)
            }
        }
        .foregroundStyle(.white)
        // Las curvas superiores quedan fuera del contenido.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    @ViewBuilder private func compact(_ view: CompactView) -> some View {
        switch view.shape {
        case .wings(let leading, let trailing):
            wings(leading, trailing)
        case .line(let line):
            line
                .font(DesignTokens.Text.compact)
                .frame(width: model.layout.frame.width, height: DesignTokens.island.peekDrop)
                .offset(x: notchOffset)
                .padding(.top, model.notch.height)
        }
    }

    /// Icono a la izquierda del notch y dato a la derecha. En uno dibujado, los dos dentro.
    private func wings(_ leading: AnyView, _ trailing: AnyView) -> some View {
        let both = DesignTokens.leadingWing + DesignTokens.trailingWing, isInside = model.layout.holdsWings
        return HStack(spacing: 0) {
            leading.frame(width: DesignTokens.leadingWing)
            Color.clear.frame(width: isInside ? max(0, model.notch.width - both) : model.notch.width)
            trailing
                .frame(width: DesignTokens.trailingWing)
                .opacity(model.layout.showsTrailing ? 1 : 0)
        }
        .font(DesignTokens.Text.compact)
        .frame(height: model.notch.height)
        .offset(x: notchOffset + (isInside ? 0 : (DesignTokens.trailingWing - DesignTokens.leadingWing) / 2))
    }

    /// Las alas no miden lo mismo, así que el notch no queda en el centro de la forma.
    private var notchOffset: CGFloat {
        model.notch.midX - model.layout.frame.midX
    }
}

private extension AnyTransition {
    /// Entra tras la forma, con un leve desenfoque, y sale antes que ella.
    static var islandContent: AnyTransition {
        .asymmetric(
            insertion: .modifier(active: Blurred(radius: 6), identity: Blurred(radius: 0))
                .combined(with: .opacity)
                .animation(DesignTokens.Motion.contentIn),
            removal: .opacity.animation(DesignTokens.Motion.contentOut)
        )
    }
}

private struct Blurred: ViewModifier {
    let radius: CGFloat
    func body(content: Content) -> some View { content.blur(radius: radius) }
}

private extension View {
    /// Fondo de una tarjeta. El cristal está por evaluar en pantalla (spike S3).
    @ViewBuilder func islandCard() -> some View {
        let shape = RoundedRectangle(cornerRadius: DesignTokens.cardRadius, style: .continuous)
        if DebugOptions.glassCards {
            glassEffect(.regular, in: shape)
        } else {
            background(DesignTokens.cardFill, in: shape)
        }
    }
}
