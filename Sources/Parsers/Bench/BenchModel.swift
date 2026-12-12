import ParsersCore
import SwiftUI

/// Parsing bench state. Lives on AppModel so it persists across navigation.
@MainActor
@Observable
final class BenchModel {
    private static let example = "2 * (3 + 4) - 10 / 5"

    var source = BenchModel.example { didSet { rerun() } }
    var options: Workbench.Options { didSet { rerun() } }
    var byToken = true { didSet { step = steps.count - 1 } }
    var step = 0

    private(set) var run: Workbench.Run

    init(language: AppLanguage) {
        let opts = Workbench.Options(language: language)
        self.options = opts
        run = Workbench.run(Self.example, options: opts)
        step = run.steps(byToken: true).count - 1
    }

    func setLanguage(_ language: AppLanguage) {
        guard options.language != language else { return }
        options.language = language
    }

    var steps: [Workbench.Event] { run.steps(byToken: byToken) }

    var current: Workbench.Event? {
        let steps = steps
        return steps.indices.contains(step) ? steps[step] : steps.last
    }

    var isAtEnd: Bool { step >= steps.count - 1 }

    /// The calc.gram analysis decides whether recursive descent loops.
    func grammarChanged(leftRecursive: Bool) {
        guard options.grammarIsLeftRecursive != leftRecursive else { return }
        options.grammarIsLeftRecursive = leftRecursive
    }

    /// Re-runs (measuring elapsed time again) and jumps to the end.
    func rerun() {
        run = Workbench.run(source, options: options)
        step = steps.count - 1
    }
}
