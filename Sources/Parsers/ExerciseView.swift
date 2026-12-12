import ParsersCore
import SwiftUI

struct ExerciseView: View {
    @Environment(AppModel.self) private var app
    @Bindable var session: ExerciseSession
    @State private var tab: BottomTab = .tests
    @State private var revealLine: Int?

    enum BottomTab: Hashable { case tests, tryIt, console }

    var body: some View {
        VStack(spacing: 0) {
            ExerciseHeader(session: session)
            Divider().overlay(Theme.hairline)
            VSplitView {
                CodeEditor(text: $session.code, marks: session.marks, focusLine: focusLine, revealLine: revealLine)
                    .frame(minHeight: 180)
                    .background(Theme.panel)
                bottomPanel
                    .frame(minHeight: 200)
            }
        }
        .toolbar { actions }
        .overlay(alignment: .top) {
            if session.justSolved { SolvedBanner().padding(.top, 70).transition(.move(edge: .top).combined(with: .opacity)) }
        }
        .animation(.easeOut(duration: 0.25), value: session.justSolved)
        .task(id: session.justSolved) {
            guard session.justSolved else { return }
            try? await Task.sleep(for: .seconds(3))
            session.dismissSolvedBanner()
        }
        .confirmationDialog(app.l("View the solution before solving?", "Ver a solução antes de resolver?"), isPresented: $session.confirmingSolution) {
            Button(app.l("View solution", "Ver a solução")) { session.openSolution() }
            Button(app.l("Keep trying", "Continuar tentando"), role: .cancel) {}
        } message: {
            Text(app.l("It'll still be here later. A single hint is usually enough to get unstuck.", "Ela continua aqui depois. Uma dica costuma bastar para destravar."))
        }
        .sheet(isPresented: $session.showingSolution) {
            SolutionSheet(session: session)
        }
        .task(id: session.exercise.id) {
            if !session.finishedOnce { session.runTests() }
        }
    }

    private var focusLine: Int? { tab == .tryIt ? traceFocusLine : nil }
    @State private var traceFocusLine: Int?

    @ToolbarContentBuilder
    private var actions: some ToolbarContent {
        ToolbarSpacer(.flexible, placement: .primaryAction)
        ToolbarItemGroup(placement: .primaryAction) {
            Button { session.resetToStarter() } label: { Label(app.l("Reset", "Recomeçar"), systemImage: "arrow.counterclockwise") }
                .disabled(session.code == session.exercise.starter)
                .help(app.l("Restore starter code (⌘Z in the editor undoes)", "Voltar ao código inicial (⌘Z no editor desfaz)"))
            Button { session.requestSolution() } label: { Label(app.l("Solution", "Solução"), systemImage: "eye") }
                .help(app.l("View solution", "Ver a solução"))
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            Button { session.runTests() } label: {
                Label(app.l("Run tests", "Rodar testes"), systemImage: "play.fill").labelStyle(.titleAndIcon)
            }
            .buttonStyle(.glassProminent)
            .help(app.l("Run all tests (⌘↩)", "Rodar todos os testes (⌘↩)"))
        }
    }

    private var bottomPanel: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Picker(app.l("Panel", "Painel"), selection: $tab) {
                    Text(app.l("Tests  \(testsBadge)", "Testes  \(testsBadge)")).monospacedDigit().tag(BottomTab.tests)
                    Text(app.l("Try it", "Experimentar")).tag(BottomTab.tryIt)
                    Text(logCount > 0 ? "Console  \(logCount)" : "Console").monospacedDigit().tag(BottomTab.console)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                Spacer()
                if session.running { ProgressView().controlSize(.small) }
                Toggle(app.l("Run on edit", "Rodar ao editar"), isOn: Binding(get: { app.progress.autoRun }, set: { app.progress.autoRun = $0 }))
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .foregroundStyle(Theme.secondary)
                    .help(app.l("Runs tests whenever the code changes", "Roda os testes a cada mudança no código"))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            Divider().overlay(Theme.hairline)
            switch tab {
            case .tests:
                TestResultsView(session: session) { line in revealLine = line } onTry: { input in
                    tab = .tryIt
                    session.runTrace(input: input)
                }
            case .tryIt:
                TryItView(session: session, focusLine: $traceFocusLine)
            case .console:
                ConsoleView(session: session)
            }
        }
    }

    private var testsBadge: String {
        if session.compileError != nil { return "!" }
        return "\(session.passedCount)/\(session.exercise.tests.count)"
    }

    private var logCount: Int {
        session.results.compactMap { $0 }.reduce(0) { $0 + $1.logs.count } + (session.trace?.logs.count ?? 0)
    }
}

struct ExerciseHeader: View {
    @Environment(AppModel.self) private var app
    let session: ExerciseSession

    var body: some View {
        let ex = session.exercise
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Eyebrow(app.l("Module \(ex.module + 1) · \(app.book.modules[ex.module])", "Módulo \(ex.module + 1) · \(app.book.modules[ex.module])"), color: Catalog.exercisesColor)
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(ex.title).font(Theme.screenTitle).foregroundStyle(Theme.text)
                    Text(ex.concept).font(.system(size: 13)).foregroundStyle(Theme.secondary)
                }
                .lineLimit(1)
            }
            Spacer(minLength: 8)
            LevelDots(level: ex.level)
            status
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 14)
    }

    private var status: StatusPill {
        if session.running { return StatusPill(text: app.l("Running", "Rodando")) }
        if session.compileError != nil { return StatusPill(text: app.l("Won't compile", "Não compila"), color: Theme.fail) }
        if session.allPassed { return StatusPill(text: app.l("Solved", "Resolvido"), color: Theme.pass) }
        if session.finishedOnce {
            return StatusPill(text: app.l("\(session.passedCount) of \(session.exercise.tests.count)", "\(session.passedCount) de \(session.exercise.tests.count)"), color: Theme.warn)
        }
        return StatusPill(text: app.l("Ready", "Pronto"))
    }
}

struct LevelDots: View {
    @Environment(AppModel.self) private var app
    let level: Int
    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...3, id: \.self) { k in
                Circle().fill(k <= level ? Catalog.exercisesColor : Theme.hairline).frame(width: 6, height: 6)
            }
        }
        .help(app.l("Difficulty \(level) of 3", "Dificuldade \(level) de 3"))
        .accessibilityElement()
        .accessibilityLabel(app.l("Difficulty \(level) of 3", "Dificuldade \(level) de 3"))
    }
}

private struct SolvedBanner: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.pass)
            Text(app.l("All tests passed.", "Todos os testes passaram.")).fontWeight(.semibold)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassEffect(.regular.tint(Theme.pass.opacity(0.2)), in: Capsule())
    }
}

private struct SolutionSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let session: ExerciseSession

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(app.l("Solution: \(session.exercise.title)", "Solução: \(session.exercise.title)")).font(.headline)
            ScrollView { CodeBlock(code: session.exercise.solution) }
                .frame(minHeight: 300)
            HStack {
                Button(app.l("Copy", "Copiar")) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(session.exercise.solution, forType: .string)
                }
                Spacer()
                Button(app.l("Close", "Fechar")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(app.l("Load in editor", "Carregar no editor")) {
                    session.loadSolution()
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .help(app.l("Replaces your code with the solution. ⌘Z in the editor undoes.", "Troca o seu código pela solução. ⌘Z no editor desfaz."))
            }
        }
        .padding(20)
        .frame(width: 640, height: 520)
    }
}

struct ConsoleView: View {
    @Environment(AppModel.self) private var app
    let session: ExerciseSession

    var body: some View {
        let lines = consoleLines
        if lines.isEmpty {
            EmptyState(
                symbol: "terminal",
                title: app.l("Nothing in console", "Nada no console"),
                detail: app.l(
                    "Use console.log(...) in your code. Output from each test and from Try it appears here.",
                    "Use console.log(...) no seu código. A saída de cada teste e do Experimentar aparece aqui."
                )
            )
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(line.source).font(Theme.mono).foregroundStyle(Theme.secondary).frame(width: 96, alignment: .leading)
                            Text(line.text).font(Theme.mono).foregroundStyle(line.text.hasPrefix("erro:") || line.text.hasPrefix("error:") ? Theme.fail : Theme.text)
                                .textSelection(.enabled)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
            }
        }
    }

    private var consoleLines: [(source: String, text: String)] {
        var out: [(String, String)] = []
        if let t = session.trace { out += t.logs.map { (app.l("try it", "experimentar"), $0) } }
        for r in session.results.compactMap({ $0 }) { out += r.logs.map { (app.l("test \(r.index + 1)", "teste \(r.index + 1)"), $0) } }
        return out
    }
}
