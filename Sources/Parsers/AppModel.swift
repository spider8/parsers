import Foundation
import Observation
import ParsersCore

/// O que fica salvo de cada exercício.
struct ExerciseProgress: Codable, Equatable {
    var code: String?
    var solved = false
    var passed = 0
    var total = 0
    var hintsShown = 0
    var tryInput: String?
    var sawSolution = false
}

struct SavedState: Codable {
    var exercises: [String: ExerciseProgress] = [:]
    var visitedChapters: Set<String> = []
    var autoRun = true
    var lastRoute: String?
    /// O calc.gram editado na tela Gramática; nil é o original.
    var grammar: String?
}

/// Progresso em ~/Library/Application Support/Parsers/progresso.json.
@MainActor
@Observable
final class ProgressStore {
    private(set) var state: SavedState
    private let url: URL
    private var saveTask: Task<Void, Never>?

    init(url: URL = ProgressStore.defaultURL) {
        self.url = url
        if let data = try? Data(contentsOf: url), let saved = try? JSONDecoder().decode(SavedState.self, from: data) {
            state = saved
        } else {
            state = SavedState()
        }
    }

    static var defaultURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Parsers/progresso.json")
    }

    func progress(_ id: String) -> ExerciseProgress { state.exercises[id] ?? ExerciseProgress() }

    func update(_ id: String, _ change: (inout ExerciseProgress) -> Void) {
        var p = progress(id)
        change(&p)
        guard p != state.exercises[id] else { return }
        state.exercises[id] = p
        scheduleSave()
    }

    var autoRun: Bool {
        get { state.autoRun }
        set { state.autoRun = newValue; scheduleSave() }
    }

    var lastRoute: String? {
        get { state.lastRoute }
        set { state.lastRoute = newValue; scheduleSave() }
    }

    /// O texto do calc.gram; voltar ao original guarda nil.
    var grammar: String {
        get { state.grammar ?? CalcGrammar.source }
        set { state.grammar = newValue == CalcGrammar.source ? nil : newValue; scheduleSave() }
    }

    func markVisited(_ chapter: String) {
        guard !state.visitedChapters.contains(chapter) else { return }
        state.visitedChapters.insert(chapter)
        scheduleSave()
    }

    func resetAll() {
        state = SavedState()
        scheduleSave()
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [state, url] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            if let data = try? JSONEncoder().encode(state) { try? data.write(to: url, options: .atomic) }
        }
    }
}

/// O que o app carrega uma vez: exercícios, runtime JS e o executor.
@MainActor
@Observable
final class AppModel {
    let book: ExerciseBook
    let guide: Guide
    let engine: GuideEngine
    let sources: RuntimeSources
    let library: ScannerLibrary
    let librarySource: LibrarySource
    let runner: ExerciseRunner
    let progress = ProgressStore()
    let bench = BenchModel()
    private var sessions: [String: ExerciseSession] = [:]

    init() {
        let dir = ResourceLocator.directory
        do {
            book = try ExerciseBook.load(from: dir)
            guide = try Guide.load(from: dir)
            engine = try GuideEngine(directory: dir)
            sources = try RuntimeSources.load(from: dir)
            library = try ScannerLibrary.load(from: dir)
        } catch {
            fatalError("Recursos do app faltando em \(dir.path): \(error)")
        }
        runner = ExerciseRunner(sources: sources)
        librarySource = LibrarySource(text: sources.scannerTypeScript)
    }

    func session(for exercise: Exercise) -> ExerciseSession {
        if let s = sessions[exercise.id] { return s }
        let s = ExerciseSession(exercise: exercise, app: self)
        sessions[exercise.id] = s
        return s
    }

    /// A análise do calc.gram atual, ou o erro de sintaxe dele.
    var grammarAnalysis: Result<GrammarAnalysis, any Error> {
        Result { try GrammarAnalysis(source: progress.grammar) }
    }

    /// Fração dos exercícios resolvidos e capítulos lidos.
    var overallProgress: Double {
        let solved = book.exercises.filter { progress.progress($0.id).solved }.count
        let chapters = progress.state.visitedChapters.count
        let total = book.exercises.count + Catalog.chapterCount
        return total == 0 ? 0 : Double(solved + min(chapters, Catalog.chapterCount)) / Double(total)
    }
}
