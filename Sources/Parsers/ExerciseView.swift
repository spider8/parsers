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
        .confirmationDialog("Ver a solução antes de resolver?", isPresented: $session.confirmingSolution) {
            Button("Ver a solução") { session.openSolution() }
            Button("Continuar tentando", role: .cancel) {}
        } message: {
            Text("Ela continua aqui depois. Uma dica costuma bastar para destravar.")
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
            Button { session.resetToStarter() } label: { Label("Recomeçar", systemImage: "arrow.counterclockwise") }
                .disabled(session.code == session.exercise.starter)
                .help("Voltar ao código inicial (⌘Z no editor desfaz)")
            Button { session.requestSolution() } label: { Label("Solução", systemImage: "eye") }
                .help("Ver a solução")
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            Button { session.runTests() } label: {
                Label("Rodar testes", systemImage: "play.fill").labelStyle(.titleAndIcon)
            }
            .buttonStyle(.glassProminent)
            .help("Rodar todos os testes (⌘↩)")
        }
    }

    private var bottomPanel: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Picker("Painel", selection: $tab) {
                    Text("Testes  \(testsBadge)").monospacedDigit().tag(BottomTab.tests)
                    Text("Experimentar").tag(BottomTab.tryIt)
                    Text(logCount > 0 ? "Console  \(logCount)" : "Console").monospacedDigit().tag(BottomTab.console)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                Spacer()
                if session.running { ProgressView().controlSize(.small) }
                Toggle("Rodar ao editar", isOn: Binding(get: { app.progress.autoRun }, set: { app.progress.autoRun = $0 }))
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .foregroundStyle(Theme.secondary)
                    .help("Roda os testes a cada mudança no código")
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
                Eyebrow("Módulo \(ex.module + 1) · \(app.book.modules[ex.module])", color: Catalog.exercisesColor)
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
        if session.running { return StatusPill(text: "Rodando") }
        if session.compileError != nil { return StatusPill(text: "Não compila", color: Theme.fail) }
        if session.allPassed { return StatusPill(text: "Resolvido", color: Theme.pass) }
        if session.finishedOnce {
            return StatusPill(text: "\(session.passedCount) de \(session.exercise.tests.count)", color: Theme.warn)
        }
        return StatusPill(text: "Pronto")
    }
}

struct LevelDots: View {
    let level: Int
    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...3, id: \.self) { k in
                Circle().fill(k <= level ? Catalog.exercisesColor : Theme.hairline).frame(width: 6, height: 6)
            }
        }
        .help("Dificuldade \(level) de 3")
        .accessibilityElement()
        .accessibilityLabel("Dificuldade \(level) de 3")
    }
}

private struct SolvedBanner: View {
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.pass)
            Text("Todos os testes passaram.").fontWeight(.semibold)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassEffect(.regular.tint(Theme.pass.opacity(0.2)), in: Capsule())
    }
}

private struct SolutionSheet: View {
    @Environment(\.dismiss) private var dismiss
    let session: ExerciseSession

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Solução: \(session.exercise.title)").font(.headline)
            ScrollView { CodeBlock(code: session.exercise.solution) }
                .frame(minHeight: 300)
            HStack {
                Button("Copiar") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(session.exercise.solution, forType: .string)
                }
                Spacer()
                Button("Fechar") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Carregar no editor") {
                    session.loadSolution()
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .help("Troca o seu código pela solução. ⌘Z no editor desfaz.")
            }
        }
        .padding(20)
        .frame(width: 640, height: 520)
    }
}

struct ConsoleView: View {
    let session: ExerciseSession

    var body: some View {
        let lines = consoleLines
        if lines.isEmpty {
            EmptyState(
                symbol: "terminal",
                title: "Nada no console",
                detail: "Use console.log(...) no seu código. A saída de cada teste e do Experimentar aparece aqui."
            )
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(line.source).font(Theme.mono).foregroundStyle(Theme.secondary).frame(width: 96, alignment: .leading)
                            Text(line.text).font(Theme.mono).foregroundStyle(line.text.hasPrefix("erro:") ? Theme.fail : Theme.text)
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
        if let t = session.trace { out += t.logs.map { ("experimentar", $0) } }
        for r in session.results.compactMap({ $0 }) { out += r.logs.map { ("teste \(r.index + 1)", $0) } }
        return out
    }
}
