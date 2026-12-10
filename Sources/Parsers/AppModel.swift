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
    /// Telas abertas por último, a mais recente primeiro.
    var recent: [Visit] = []

    struct Visit: Codable, Equatable {
        let route: String
        let at: Date
    }

    init() {}

    /// Campo que falta no arquivo fica com o valor padrão: um progresso salvo por uma versão
    /// anterior do app continua valendo quando o estado ganha campos novos.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        exercises = try c.decodeIfPresent([String: ExerciseProgress].self, forKey: .exercises) ?? [:]
        visitedChapters = try c.decodeIfPresent(Set<String>.self, forKey: .visitedChapters) ?? []
        autoRun = try c.decodeIfPresent(Bool.self, forKey: .autoRun) ?? true
        lastRoute = try c.decodeIfPresent(String.self, forKey: .lastRoute)
        grammar = try c.decodeIfPresent(String.self, forKey: .grammar)
        recent = try c.decodeIfPresent([Visit].self, forKey: .recent) ?? []
    }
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

    /// Guarda a tela aberta para reabrir o app nela e para a lista de recentes das Boas-vindas.
    func visit(_ route: Route, at date: Date = .now) {
        state.lastRoute = route.key
        if route != .welcome {
            state.recent.removeAll { $0.route == route.key }
            state.recent.insert(SavedState.Visit(route: route.key, at: date), at: 0)
            if state.recent.count > 6 { state.recent.removeLast(state.recent.count - 6) }
        }
        scheduleSave()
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
    /// Pedido de confirmação para zerar o progresso, vindo do menu do app ou do rodapé da barra lateral.
    var confirmingReset = false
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

    /// Volta o app ao estado de primeira abertura: código dos exercícios, testes, dicas,
    /// capítulos lidos, recentes e o calc.gram. As sessões abertas saem junto, senão o código
    /// que elas guardam em memória seria salvo de novo.
    func resetProgress() {
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        progress.resetAll()
    }

    /// A análise do calc.gram atual, ou o erro de sintaxe dele.
    var grammarAnalysis: Result<GrammarAnalysis, any Error> {
        Result { try GrammarAnalysis(source: progress.grammar) }
    }

    /// "5 regras · 2 avisos", para a barra lateral e a tela Gramática.
    var grammarSummary: String {
        guard case .success(let a) = grammarAnalysis else { return "erro de sintaxe" }
        let problems = a.leftRecursive.count + a.undefined.count + a.unreachable.count
        let rules = a.rules.count == 1 ? "1 regra" : "\(a.rules.count) regras"
        return problems == 0 ? rules + " · nada a corrigir" : rules + " · " + (problems == 1 ? "1 aviso" : "\(problems) avisos")
    }

    /// Nome da tela e da seção onde ela fica, para a barra de navegação e os recentes.
    func title(of route: Route) -> String {
        switch route {
        case .welcome: "Boas-vindas"
        case .exercise(let id): book.exercise(id: id)?.title ?? ""
        default: Catalog.item(for: route)?.item.title ?? ""
        }
    }

    func section(of route: Route) -> String? {
        switch route {
        case .welcome: nil
        case .exercise(let id): book.exercise(id: id).map { "Exercícios › " + book.modules[$0.module] }
        default: Catalog.item(for: route)?.section.title
        }
    }

    /// Fração dos exercícios resolvidos e capítulos lidos.
    var overallProgress: Double {
        let solved = book.exercises.filter { progress.progress($0.id).solved }.count
        let chapters = progress.state.visitedChapters.count
        let total = book.exercises.count + Catalog.chapterCount
        return total == 0 ? 0 : Double(solved + min(chapters, Catalog.chapterCount)) / Double(total)
    }
}
