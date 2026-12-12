import ParsersCore
import SwiftUI

/// "Ordem de criação dos nós para 1 + 2 * 3": a mesma árvore numerada em pré-ordem (top-down)
/// e em pós-ordem (bottom-up). Reproduzir acende os nós na ordem dos números.
struct BuildOrderDemo: View {
    @Environment(AppModel.self) private var app
    /// Quantos nós já nasceram; nil mostra a árvore inteira, como antes de reproduzir.
    @State private var step: Int?
    @State private var runs = 0

    var body: some View {
        let trees = try? app.engine.buildOrderTrees()
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Spacer()
                Button { runs += 1 } label: {
                    Label(app.l("Play", "Reproduzir"), systemImage: "play.fill")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            if let trees {
                DuoPanels {
                    PanelLabel("Top-down", note: app.l("parent is created before children", "o pai nasce antes dos filhos"))
                    TreeView(roots: [shown(trees.topDown)])
                        .accessibilityLabel(app.l("Tree numbered in pre-order", "Árvore numerada em pré-ordem"))
                } trailing: {
                    PanelLabel("Bottom-up", note: app.l("children are created before parent", "os filhos nascem antes do pai"))
                    TreeView(roots: [shown(trees.bottomUp)])
                        .accessibilityLabel(app.l("Tree numbered in post-order", "Árvore numerada em pós-ordem"))
                }
            }
        }
        .task(id: runs) {
            guard runs > 0, let total = trees?.total else { return }
            step = 0
            for k in 1...total {
                do { try await Task.sleep(for: .milliseconds(420)) } catch { return }
                step = k
            }
        }
    }

    private func shown(_ tree: GuideTree) -> GuideTree {
        step.map { tree.revealed(upTo: $0) } ?? tree
    }
}
