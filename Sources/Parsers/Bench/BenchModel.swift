import ParsersCore
import SwiftUI

/// O estado da Bancada de parsing. Fica no AppModel para sobreviver à navegação.
@MainActor
@Observable
final class BenchModel {
    private static let example = "2 * (3 + 4) - 10 / 5"

    var source = BenchModel.example { didSet { rerun() } }
    var options = Workbench.Options() { didSet { rerun() } }
    var byToken = true { didSet { step = steps.count - 1 } }
    var step = 0

    private(set) var run: Workbench.Run

    init() {
        run = Workbench.run(Self.example, options: Workbench.Options())
        step = run.steps(byToken: true).count - 1
    }

    var steps: [Workbench.Event] { run.steps(byToken: byToken) }

    var current: Workbench.Event? {
        let steps = steps
        return steps.indices.contains(step) ? steps[step] : steps.last
    }

    var isAtEnd: Bool { step >= steps.count - 1 }

    /// A análise do calc.gram decide se a descida entra em laço.
    func grammarChanged(leftRecursive: Bool) {
        guard options.grammarIsLeftRecursive != leftRecursive else { return }
        options.grammarIsLeftRecursive = leftRecursive
    }

    /// Roda de novo (o tempo é medido outra vez) e vai para o fim.
    func rerun() {
        run = Workbench.run(source, options: options)
        step = steps.count - 1
    }
}
