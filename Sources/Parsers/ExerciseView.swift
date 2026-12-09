import ParsersCore
import SwiftUI

struct ExerciseView: View {
    @Environment(AppModel.self) private var app
    @Bindable var session: ExerciseSession
    @State private var tab: BottomTab = .tests
    @State private var revealLine: Int?
    @State private var confirmSolution = false
    @State private var showSolution = false

    enum BottomTab: Hashable { case tests, tryIt, console }

    var body: some View {
        VStack(spacing: 0) {
            ExerciseHeader(session: session)
            Divider().overlay(Theme.hairline)
            VSplitView {
                CodeEditor(text: $session.code, marks: session.marks, focusLine: focusLine, revealLine: revealLine)
                    .frame(minHeight: 180)
                    .background(Theme.panel.opacity(0.5))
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
        .confirmationDialog("Ver a solução antes de resolver?", isPresented: $confirmSolution) {
            Button("Ver a solução") { openSolution() }
            Button("Continuar tentando", role: .cancel) {}
        } message: {
            Text("Ela continua aqui depois. Uma dica costuma bastar para destravar.")
        }
        .sheet(isPresented: $showSolution) {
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
                .help("Voltar ao código inicial (dá para desfazer com ⌘Z)")
            Button {
                if session.progress.solved || session.progress.sawSolution { openSolution() } else { confirmSolution = true }
            } label: { Label("Solução", systemImage: "eye") }
                .help("Ver a solução")
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            Button { session.runTests() } label: {
                Label("Rodar testes", systemImage: "play.fill").labelStyle(.titleAndIcon)
            }
            .buttonStyle(.glassProminent)
            .keyboardShortcut(.return, modifiers: .command)
            .help("Rodar todos os testes (⌘↩)")
        }
    }

    private func openSolution() {
        session.noteSolutionSeen()
        showSolution = true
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
                    .font(.system(size: 12))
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
            VStack(alignment: .leading, spacing: 4) {
                LabelText("Módulo \(ex.module + 1) · \(app.book.modules[ex.module])", color: Catalog.exercisesColor)
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(ex.title).font(.system(size: 22, weight: .semibold))
                    Text(ex.concept).font(.system(size: 13)).foregroundStyle(Theme.secondary)
                }
            }
            Spacer()
            LevelDots(level: ex.level)
            StatusPill(session: session)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }
}

struct LevelDots: View {
    let level: Int
    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...3, id: \.self) { k in
                Circle().fill(k <= level ? Catalog.exercisesColor : Theme.codeBackground).frame(width: 6, height: 6)
            }
        }
        .help("Dificuldade \(level) de 3")
        .accessibilityLabel("Dificuldade \(level) de 3")
    }
}

private struct StatusPill: View {
    let session: ExerciseSession

    var body: some View {
        let (text, color): (String, Color) = {
            if session.running { return ("RODANDO", Theme.secondary) }
            if session.compileError != nil { return ("NÃO COMPILA", Theme.fail) }
            if session.allPassed { return ("RESOLVIDO", Theme.pass) }
            if session.finishedOnce { return ("\(session.passedCount) DE \(session.exercise.tests.count)", Theme.warn) }
            return ("PRONTO", Theme.secondary)
        }()
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text).font(Theme.label()).tracking(1).foregroundStyle(color)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(color.opacity(0.12), in: Capsule())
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
        ScrollView {
            if lines.isEmpty {
                Text("Nada no console. Use console.log(...) no seu código; a saída de cada teste e do Experimentar aparece aqui.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(line.source).font(Theme.mono).foregroundStyle(Theme.tertiary).frame(width: 90, alignment: .leading)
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
