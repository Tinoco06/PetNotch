import IslandCore
import SwiftUI

extension [IslandModel.Item] {
    /// Las filas que ocupan todas juntas.
    var rows: Int { reduce(0) { $0 + $1.rows } }
}

/// Lo que la vista necesita para dibujarse. Lo escribe `IslandController`, siempre de una vez,
/// para que forma y contenido se animen juntos.
@Observable
final class IslandModel {
    /// Lo que hay dentro de la isla.
    enum Content {
        case empty
        case compact(id: String, CompactView)
        case peek([Item], compact: CompactView?)
        case expanded([Item])
    }

    struct Item: Identifiable {
        let id: String
        let view: AnyView
        /// Lo que mide de alto, en tarjetas normales.
        var rows = 1
    }

    var phase = IslandState.Phase.hidden
    /// El notch dentro de la ventana, con el origen arriba a la izquierda.
    var notch = CGRect.zero
    var layout = IslandLayout(phase: .hidden, notch: .zero, wings: .none, trailingGap: 0, metrics: DesignTokens.island)
    var content = Content.empty
    /// Cabecera del panel abierto.
    var pages: [PanelPage] = []
    var page = PanelPage.now
    var isFocusMode = false

    /// Color del aviso a la vista, si lo tiene.
    var tint: Color? {
        if case .compact(_, let view) = content { view.tint } else { nil }
    }

    @ObservationIgnored var onClick: () -> Void = {}
    /// Sin cursor, para VoiceOver.
    @ObservationIgnored var onOpen: () -> Void = {}
    @ObservationIgnored var onDismiss: () -> Void = {}
    @ObservationIgnored var onPage: (PanelPage) -> Void = { _ in }
    @ObservationIgnored var onFocusMode: () -> Void = {}
    @ObservationIgnored var onSettings: () -> Void = {}
}
