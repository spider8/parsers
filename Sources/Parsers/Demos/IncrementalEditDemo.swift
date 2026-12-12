import ParsersCore
import SwiftUI

/// "Editar 3 para 30 dentro de g()": a árvore depois da edição, com o caminho recriado em
/// destaque e as subárvores reaproveitadas tracejadas.
struct IncrementalEditDemo: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        TreeView(roots: [IncrementalEdit.tree(for: app.language)], fresh: IncrementalEdit.rebuiltIDs)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(app.l(
                "Tree after the edit: the path from leaf 30 up to the root was recreated; the subtrees of f and h were reused",
                "Árvore depois da edição: o caminho da folha 30 até a raiz foi recriado; as subárvores de f e h foram reaproveitadas"
            ))
    }
}
