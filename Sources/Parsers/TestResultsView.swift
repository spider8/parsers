import ParsersCore
import SwiftUI

struct TestResultsView: View {
    @Environment(AppModel.self) private var app
    let session: ExerciseSession
    let onReveal: (Int) -> Void
    let onTry: (String) -> Void
    @State private var onlyFailures = false
    @State private var expanded: Set<Int> = []

    var body: some View {
        VStack(spacing: 0) {
            if let e = session.compileError {
                CompileErrorRow(error: e, onReveal: onReveal)
            }
            summary
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(visibleIndices, id: \.self) { i in
                        TestRow(
                            index: i,
                            test: session.exercise.tests[i],
                            outcome: session.results[i],
                            running: session.running,
                            expanded: expanded.contains(i),
                            ruleLine: session.ruleLine,
                            onToggle: { toggle(i) },
                            onReveal: onReveal,
                            onTry: onTry
                        )
                        Divider().overlay(Theme.hairline)
                    }
                    if onlyFailures, visibleIndices.isEmpty, !session.running {
                        Text(app.l("No failures.", "Nenhuma falha.")).foregroundStyle(Theme.secondary).padding(20)
                    }
                }
            }
        }
    }

    private var summary: some View {
        let total = session.exercise.tests.count
        return HStack(spacing: 12) {
            ProgressView(value: Double(session.passedCount), total: Double(total))
                .tint(session.allPassed ? Theme.pass : Theme.warn)
                .frame(width: 160)
            Text(app.l("\(session.passedCount) of \(total) passed", "\(session.passedCount) de \(total) passaram"))
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(Theme.secondary)
            Spacer()
            Toggle(app.l("Failures only", "Só as falhas"), isOn: $onlyFailures).toggleStyle(.checkbox).font(.system(size: 12))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private var visibleIndices: [Int] {
        session.exercise.tests.indices.filter { i in
            !onlyFailures || session.results[i].map { !$0.passed } ?? false
        }
    }

    private func toggle(_ i: Int) {
        if expanded.contains(i) { expanded.remove(i) } else { expanded.insert(i) }
    }
}

private struct CompileErrorRow: View {
    @Environment(AppModel.self) private var app
    let error: CompileError
    let onReveal: (Int) -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "exclamationmark.octagon.fill").foregroundStyle(Theme.fail)
            VStack(alignment: .leading, spacing: 4) {
                Text(app.l("Code doesn't compile", "O código não compila")).fontWeight(.semibold)
                Text(error.message).font(Theme.mono).foregroundStyle(Theme.prose).textSelection(.enabled)
            }
            Spacer()
            if let line = error.line {
                Button(app.l("Go to line \(line)", "Ir para a linha \(line)")) { onReveal(line) }
            }
        }
        .padding(14)
        .background(Theme.fail.opacity(0.1))
    }
}

/// Short failure reason text, matching the playground.
func whyText(_ test: ExerciseTest, _ r: TestOutcome, language: AppLanguage) -> String {
    let e = r.error
    switch r.why {
    case "value": return r.gotShort ?? ""
    case "accepted": return language.pick("accepted → ", "aceitou → ") + (r.gotShort ?? "")
    case "rejected":
        let pos = e?.pos.map(String.init) ?? "?"
        return language.pick("rejected at pos. \(pos): \(e?.message ?? "")", "rejeitou na pos. \(pos): \(e?.message ?? "")")
    case "pos":
        let pos = e?.pos.map(String.init) ?? "?"
        let exp = test.pos.map(String.init) ?? "?"
        return language.pick("rejected at pos. \(pos) (expected: \(exp))", "rejeitou na pos. \(pos) (esperado: \(exp))")
    case "runtime": return "\(e?.name ?? language.pick("Error", "Erro")): \(e?.message ?? "")"
    case "fatal":
        switch e?.fatal {
        case "leftrec": return language.pick("left recursion", "recursão à esquerda")
        case "timeout": return language.pick("timed out: infinite loop?", "tempo esgotado: laço infinito?")
        case "skipped": return language.pick("skipped", "não rodou")
        case "noparse": return language.pick("missing parse()", "falta parse()")
        case "depth": return language.pick("infinite recursion", "recursão sem fim")
        case "calls": return language.pick("too many calls", "chamadas demais")
        default: return e?.message ?? ""
        }
    default: return ""
    }
}

private struct TestRow: View {
    @Environment(AppModel.self) private var app
    let index: Int
    let test: ExerciseTest
    let outcome: TestOutcome?
    let running: Bool
    let expanded: Bool
    let ruleLine: (String?) -> Int?
    let onToggle: () -> Void
    let onReveal: (Int) -> Void
    let onTry: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onToggle) {
                HStack(spacing: 10) {
                    statusIcon.frame(width: 16)
                    Text(visibleInput(test.input, language: app.language))
                        .font(Theme.mono)
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(app.l("EXPECTED", "ESPERADO")).font(Theme.label(8)).foregroundStyle(Theme.tertiary)
                        expected.lineLimit(1)
                    }
                    .frame(width: 220, alignment: .leading)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(app.l("GOT", "OBTIDO")).font(Theme.label(8)).foregroundStyle(Theme.tertiary)
                        Text(gotText).font(Theme.mono).foregroundStyle(gotColor).lineLimit(1)
                    }
                    .frame(width: 240, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.tertiary)
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if expanded { detail.padding(.horizontal, 40).padding(.bottom, 12) }
        }
        .background(outcome.map { $0.passed ? Color.clear : Theme.fail.opacity(0.05) } ?? .clear)
    }

    @ViewBuilder private var statusIcon: some View {
        if let r = outcome {
            if r.passed { Image(systemName: "checkmark").foregroundStyle(Theme.pass) }
            else if r.error?.fatal == "timeout" { Image(systemName: "clock").foregroundStyle(Theme.fail) }
            else { Image(systemName: "xmark").foregroundStyle(Theme.fail) }
        } else if running {
            Image(systemName: "circle.dotted").foregroundStyle(Theme.tertiary)
        } else {
            Image(systemName: "circle").foregroundStyle(Theme.tertiary)
        }
    }

    @ViewBuilder private var expected: some View {
        switch test.kind {
        case .reject:
            Text(app.l("rejects", "rejeita") + (test.pos.map { " · pos. \($0)" } ?? "")).font(Theme.mono).foregroundStyle(TokenPalette.op)
        case .accept:
            Text(app.l("accepts", "aceita")).font(Theme.mono).foregroundStyle(TokenPalette.string)
        case .value:
            let short = test.expectedShort ?? ""
            Text(CodePalette.attributed(short, spans: Highlighter.value(short)))
        }
    }

    private var gotText: String {
        guard let r = outcome else { return running ? "…" : "" }
        if r.passed {
            if test.reject {
                return app.l("rejected", "rejeitou") + (r.error?.pos.map { app.l(" at pos. \($0)", " na pos. \($0)") } ?? "")
            }
            return r.gotShort ?? app.l("accepted", "aceitou")
        }
        return whyText(test, r, language: app.language)
    }

    private var gotColor: Color {
        guard let r = outcome else { return Theme.secondary }
        return r.passed ? Theme.secondary : Theme.fail
    }

    @ViewBuilder private var detail: some View {
        VStack(alignment: .leading, spacing: 10) {
            DetailField(title: app.l("Input", "Entrada")) {
                CaretInput(input: test.input, errorPos: outcome?.error?.kind == "parse" ? outcome?.error?.pos : nil,
                           expectedPos: outcome?.why == "pos" ? test.pos : nil)
            }
            DetailField(title: app.l("Expected", "Esperado")) {
                switch test.kind {
                case .reject:
                    Text(app.l("reject with ParseError", "rejeitar com ParseError") + (test.pos.map { app.l(" at position \($0)", " na posição \($0)") } ?? "")).font(.system(size: 12))
                case .accept:
                    Text(app.l("accept (any value)", "aceitar (qualquer valor)")).font(.system(size: 12))
                case .value:
                    ValueText(text: test.expectedPretty ?? "")
                }
            }
            if let r = outcome {
                DetailField(title: app.l("Got", "Obtido")) {
                    if let e = r.error {
                        switch e.kind {
                        case "parse":
                            let pos = e.pos.map(String.init) ?? "?"
                            Text(app.l("ParseError at position \(pos): \(e.message)", "ParseError na posição \(pos): \(e.message)")).font(.system(size: 12))
                        case "runtime":
                            let errName = e.name ?? app.l("Error", "Erro")
                            Text("\(errName): \(e.message)" + (e.line.map { app.l(" (line \($0))", " (linha \($0))") } ?? ""))
                                .font(.system(size: 12)).foregroundStyle(Theme.fail)
                        default: Text(e.message).font(.system(size: 12)).foregroundStyle(Theme.fail)
                        }
                    } else if let got = r.got {
                        ValueText(text: got, highlightAgainst: test.expectedPretty)
                    }
                }
                if !r.logs.isEmpty {
                    DetailField(title: "Console") {
                        Text(r.logs.joined(separator: "\n")).font(Theme.mono).foregroundStyle(Theme.secondary)
                    }
                }
            }
            HStack {
                Button { onTry(test.input) } label: { Label(app.l("Open in Try it", "Abrir no Experimentar"), systemImage: "play") }
                if let e = outcome?.error, e.kind != "parse", let line = e.line ?? (e.fatal == "leftrec" ? ruleLine(e.rule) : nil) {
                    Button(app.l("Go to line \(line)", "Ir para a linha \(line)")) { onReveal(line) }
                }
            }
            .controlSize(.small)
        }
        .textSelection(.enabled)
    }
}

private struct DetailField<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            LabelText(title, color: Theme.tertiary).frame(width: 80, alignment: .leading)
            content.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A entrada com marcadores na posição do erro (vermelho) e na esperada (verde).
struct CaretInput: View {
    @Environment(AppModel.self) private var app
    let input: String
    let errorPos: Int?
    let expectedPos: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(visibleInput(input, language: app.language)).font(Theme.mono)
            if errorPos != nil || expectedPos != nil {
                ZStack(alignment: .leading) {
                    if let p = expectedPos { caret(at: p, color: Theme.pass) }
                    if let p = errorPos { caret(at: p, color: Theme.fail) }
                }
            }
        }
    }

    private func caret(at pos: Int, color: Color) -> some View {
        Text(String(repeating: " ", count: max(0, pos)) + "^").font(Theme.mono).foregroundStyle(color)
    }
}

/// Shows spaces and line breaks in inputs so tests like " 12:30" remain visible.
func visibleInput(_ s: String, language: AppLanguage) -> String {
    if s.isEmpty { return language.pick("(empty)", "(vazio)") }
    return s.replacingOccurrences(of: "\n", with: "↵").replacingOccurrences(of: "\t", with: "⇥")
}

struct ValueText: View {
    let text: String
    var highlightAgainst: String?

    var body: some View {
        if let other = highlightAgainst, other != text {
            // Linhas que não existem no esperado ficam marcadas.
            let expected = Set(other.split(separator: "\n").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ", ")) })
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(text.split(separator: "\n", omittingEmptySubsequences: false).enumerated()), id: \.offset) { _, line in
                    let s = String(line)
                    Text(CodePalette.attributed(s, spans: Highlighter.value(s)))
                        .background(expected.contains(s.trimmingCharacters(in: CharacterSet(charactersIn: ", "))) ? Color.clear : Theme.fail.opacity(0.18))
                }
            }
        } else {
            Text(CodePalette.attributed(text, spans: Highlighter.value(text)))
        }
    }
}
