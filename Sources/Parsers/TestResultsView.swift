import ParsersCore
import SwiftUI

struct TestResultsView: View {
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
                        Text("Nenhuma falha.").foregroundStyle(Theme.secondary).padding(20)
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
            Text("\(session.passedCount) de \(total) passaram")
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(Theme.secondary)
            Spacer()
            Toggle("Só as falhas", isOn: $onlyFailures).toggleStyle(.checkbox).font(.system(size: 12))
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
    let error: CompileError
    let onReveal: (Int) -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "exclamationmark.octagon.fill").foregroundStyle(Theme.fail)
            VStack(alignment: .leading, spacing: 4) {
                Text("O código não compila").fontWeight(.semibold)
                Text(error.message).font(Theme.mono).foregroundStyle(Theme.prose).textSelection(.enabled)
            }
            Spacer()
            if let line = error.line {
                Button("Ir para a linha \(line)") { onReveal(line) }
            }
        }
        .padding(14)
        .background(Theme.fail.opacity(0.1))
    }
}

/// Texto curto do motivo de uma falha, igual ao do playground.
func whyText(_ test: ExerciseTest, _ r: TestOutcome) -> String {
    let e = r.error
    switch r.why {
    case "value": return r.gotShort ?? ""
    case "accepted": return "aceitou → " + (r.gotShort ?? "")
    case "rejected": return "rejeitou na pos. \(e?.pos.map(String.init) ?? "?"): \(e?.message ?? "")"
    case "pos": return "rejeitou na pos. \(e?.pos.map(String.init) ?? "?") (esperado: \(test.pos.map(String.init) ?? "?"))"
    case "runtime": return "\(e?.name ?? "Erro"): \(e?.message ?? "")"
    case "fatal":
        switch e?.fatal {
        case "leftrec": return "recursão à esquerda"
        case "timeout": return "tempo esgotado: laço infinito?"
        case "skipped": return "não rodou"
        case "noparse": return "falta parse()"
        case "depth": return "recursão sem fim"
        case "calls": return "chamadas demais"
        default: return e?.message ?? ""
        }
    default: return ""
    }
}

private struct TestRow: View {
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
                    Text(visibleInput(test.input))
                        .font(Theme.mono)
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("ESPERADO").font(Theme.label(8)).foregroundStyle(Theme.tertiary)
                        expected.lineLimit(1)
                    }
                    .frame(width: 220, alignment: .leading)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("OBTIDO").font(Theme.label(8)).foregroundStyle(Theme.tertiary)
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
            Text("rejeita" + (test.pos.map { " · pos. \($0)" } ?? "")).font(Theme.mono).foregroundStyle(TokenPalette.op)
        case .accept:
            Text("aceita").font(Theme.mono).foregroundStyle(TokenPalette.string)
        case .value:
            let short = test.expectedShort ?? ""
            Text(CodePalette.attributed(short, spans: Highlighter.value(short)))
        }
    }

    private var gotText: String {
        guard let r = outcome else { return running ? "…" : "" }
        if r.passed {
            if test.reject { return "rejeitou" + (r.error?.pos.map { " na pos. \($0)" } ?? "") }
            return r.gotShort ?? "aceitou"
        }
        return whyText(test, r)
    }

    private var gotColor: Color {
        guard let r = outcome else { return Theme.secondary }
        return r.passed ? Theme.secondary : Theme.fail
    }

    @ViewBuilder private var detail: some View {
        VStack(alignment: .leading, spacing: 10) {
            DetailField(title: "Entrada") {
                CaretInput(input: test.input, errorPos: outcome?.error?.kind == "parse" ? outcome?.error?.pos : nil,
                           expectedPos: outcome?.why == "pos" ? test.pos : nil)
            }
            DetailField(title: "Esperado") {
                switch test.kind {
                case .reject:
                    Text("rejeitar com ParseError" + (test.pos.map { " na posição \($0)" } ?? "")).font(.system(size: 12))
                case .accept:
                    Text("aceitar (qualquer valor)").font(.system(size: 12))
                case .value:
                    ValueText(text: test.expectedPretty ?? "")
                }
            }
            if let r = outcome {
                DetailField(title: "Obtido") {
                    if let e = r.error {
                        switch e.kind {
                        case "parse": Text("ParseError na posição \(e.pos.map(String.init) ?? "?"): \(e.message)").font(.system(size: 12))
                        case "runtime":
                            Text("\(e.name ?? "Erro"): \(e.message)" + (e.line.map { " (linha \($0))" } ?? ""))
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
                Button { onTry(test.input) } label: { Label("Abrir no Experimentar", systemImage: "play") }
                if let e = outcome?.error, e.kind != "parse", let line = e.line ?? (e.fatal == "leftrec" ? ruleLine(e.rule) : nil) {
                    Button("Ir para a linha \(line)") { onReveal(line) }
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
    let input: String
    let errorPos: Int?
    let expectedPos: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(visibleInput(input)).font(Theme.mono)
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

/// Mostra espaços e quebras de linha da entrada, para que testes como " 12:30" fiquem visíveis.
func visibleInput(_ s: String) -> String {
    if s.isEmpty { return "(vazio)" }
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
