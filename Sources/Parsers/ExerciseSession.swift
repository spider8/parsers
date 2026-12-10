import Foundation
import Observation
import ParsersCore

/// O estado de um exercício aberto: código, resultados dos testes e o último "Experimentar".
@MainActor
@Observable
final class ExerciseSession {
    let exercise: Exercise
    private unowned let app: AppModel

    var code: String {
        didSet {
            guard code != oldValue else { return }
            app.progress.update(exercise.id) { $0.code = code }
            if app.progress.autoRun { scheduleRun() }
        }
    }

    private(set) var results: [TestOutcome?]
    private(set) var compileError: CompileError?
    private(set) var running = false
    private(set) var finishedOnce = false
    /// Exercício recém-resolvido nesta execução (para a comemoração).
    private(set) var justSolved = false

    var tryInput: String {
        didSet { app.progress.update(exercise.id) { $0.tryInput = tryInput } }
    }
    /// A tela mostra a confirmação e a folha da solução; o pedido também vem do menu Exercício.
    var confirmingSolution = false
    var showingSolution = false

    private(set) var trace: TraceResult?
    private(set) var traceInput = ""
    private(set) var tracing = false

    private var suiteTask: Task<Void, Never>?
    private var debounce: Task<Void, Never>?
    private var traceTask: Task<Void, Never>?

    init(exercise: Exercise, app: AppModel) {
        self.exercise = exercise
        self.app = app
        let saved = app.progress.progress(exercise.id)
        code = saved.code ?? exercise.starter
        tryInput = saved.tryInput ?? exercise.sample
        results = Array(repeating: nil, count: exercise.tests.count)
    }

    var passedCount: Int { results.compactMap { $0 }.filter(\.passed).count }
    var failedCount: Int { results.compactMap { $0 }.filter { !$0.passed }.count }
    var allPassed: Bool { finishedOnce && compileError == nil && passedCount == exercise.tests.count }

    /// Para tudo o que ainda poderia gravar no progresso depois de ele ser zerado.
    func cancelPending() {
        suiteTask?.cancel()
        debounce?.cancel()
        traceTask?.cancel()
    }

    var progress: ExerciseProgress { app.progress.progress(exercise.id) }
    var hintsShown: Int { progress.hintsShown }

    func showNextHint() {
        app.progress.update(exercise.id) { $0.hintsShown = min(exercise.hints.count, $0.hintsShown + 1) }
    }

    func hideHints() {
        app.progress.update(exercise.id) { $0.hintsShown = 0 }
    }

    /// Quem já resolveu ou já viu a solução abre direto; os outros confirmam antes.
    func requestSolution() {
        if progress.solved || progress.sawSolution { openSolution() } else { confirmingSolution = true }
    }

    func openSolution() {
        app.progress.update(exercise.id) { $0.sawSolution = true }
        showingSolution = true
    }

    func dismissSolvedBanner() { justSolved = false }

    func resetToStarter() { code = exercise.starter }
    func loadSolution() { code = exercise.solution }

    // MARK: Testes

    private func scheduleRun() {
        debounce?.cancel()
        debounce = Task {
            try? await Task.sleep(for: .milliseconds(650))
            guard !Task.isCancelled else { return }
            runTests()
        }
    }

    func runTests() {
        debounce?.cancel()
        suiteTask?.cancel()
        let code = self.code
        let stream = app.runner.suite(code: code, exercise: exercise)
        results = Array(repeating: nil, count: exercise.tests.count)
        compileError = nil
        running = true
        justSolved = false
        // O Experimentar na tela é de um código que não existe mais: refaz com a mesma entrada.
        if trace != nil { startTrace(traceInput) }
        suiteTask = Task {
            for await event in stream {
                if Task.isCancelled { return }
                switch event {
                case .compileFailed(let e): compileError = e
                case .test(let t): results[t.index] = t
                case .finished: finish()
                }
            }
        }
    }

    private func finish() {
        running = false
        finishedOnce = true
        let all = allPassed
        let was = progress.solved
        app.progress.update(exercise.id) {
            $0.solved = $0.solved || all
            $0.passed = compileError == nil ? passedCount : 0
            $0.total = exercise.tests.count
        }
        justSolved = all && !was
    }

    /// Marcas no editor: o erro de compilação ou a primeira exceção que aponta uma linha.
    var marks: [LineMark] {
        if let e = compileError, let line = e.line { return [LineMark(line: line, message: e.message)] }
        for r in results.compactMap({ $0 }) {
            guard let err = r.error, err.kind != "parse" else { continue }
            if let line = err.line ?? ruleLine(err.rule) { return [LineMark(line: line, message: err.message)] }
        }
        if let e = trace?.compileError, let line = e.line { return [LineMark(line: line, message: e.message)] }
        return []
    }

    /// Linha onde a função `name` é declarada no código atual.
    func ruleLine(_ name: String?) -> Int? {
        guard let name else { return nil }
        var line = 1
        for raw in code.split(separator: "\n", omittingEmptySubsequences: false) {
            let t = raw.drop { $0 == " " }
            if t.hasPrefix("function \(name)(") || t.hasPrefix("function \(name) (") || t.hasPrefix("function \(name)<") {
                return line
            }
            line += 1
        }
        return nil
    }

    // MARK: Experimentar

    func runTrace(input: String? = nil) {
        if let input { tryInput = input }
        startTrace(tryInput)
    }

    private func startTrace(_ text: String) {
        traceTask?.cancel()
        let code = self.code
        tracing = true
        traceTask = Task {
            let result = await app.runner.trace(code: code, exercise: exercise, input: text)
            guard !Task.isCancelled else { return }
            trace = result
            traceInput = text
            tracing = false
        }
    }
}
