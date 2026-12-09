import ParsersCore
import SwiftUI

/// "Editar 3 para 30 dentro de g()": a árvore depois da edição, com o caminho recriado em
/// destaque e as subárvores reaproveitadas tracejadas.
struct IncrementalEditDemo: View {
    var body: some View {
        TreeView(roots: [IncrementalEdit.tree], fresh: IncrementalEdit.rebuiltIDs)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Árvore depois da edição: o caminho da folha 30 até a raiz foi recriado; as subárvores de f e h foram reaproveitadas")
    }
}
