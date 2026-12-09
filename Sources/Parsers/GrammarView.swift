import ParsersCore
import SwiftUI

/// O calc.gram que a bancada usa: editável, analisado a cada tecla e desenhado como diagramas.
struct GrammarView: View {
    @Environment(AppModel.self) private var app
    @Environment(Navigator.self) private var nav

    var body: some View {
        @Bindable var progress = app.progress
        let analysis = app.grammarAnalysis
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("CONSTRUA SEU PARSER")
                        .font(Theme.label(10.5))
                        .tracking(1)
                        .foregroundStyle(Theme.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(CalcGrammar.fileName)
                            .font(.system(size: 28, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Theme.text)
                        Text(summary(analysis))
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    CodeEditor(text: $progress.grammar, language: .ebnf, marks: marks(analysis))
                        .frame(height: 210)
                        .background(Theme.codeBackground.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.hairline))
                    HStack(spacing: 10) {
                        Button("Restaurar o original") { progress.grammar = CalcGrammar.source }
                            .disabled(progress.grammar == CalcGrammar.source)
                        Button("Abrir na bancada") { nav.go(.bench) }
                        Spacer()
                        Text("Salvo automaticamente.").font(.system(size: 11)).foregroundStyle(Theme.tertiary)
                    }
                    .controlSize(.small)
                }

                switch analysis {
                case .success(let result):
                    AnalysisPanel(analysis: result)
                    VStack(alignment: .leading, spacing: 10) {
                        LabelText("Diagramas de sintaxe")
                        GrammarPanel(grammar: progress.grammar)
                    }
                case .failure(let error):
                    Label(message(error), systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.fail)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.fail.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                }
            }
            .frame(maxWidth: 820, alignment: .leading)
            .padding(.horizontal, 44)
            .padding(.top, 30)
            .padding(.bottom, 60)
            .frame(maxWidth: .infinity)
        }
    }

    private func summary(_ analysis: Result<GrammarAnalysis, any Error>) -> String {
        guard case .success(let a) = analysis else { return "erro de sintaxe" }
        let problems = a.leftRecursive.count + a.undefined.count + a.unreachable.count
        let rules = a.rules.count == 1 ? "1 regra" : "\(a.rules.count) regras"
        return problems == 0 ? rules + " · nada a corrigir" : rules + " · " + (problems == 1 ? "1 aviso" : "\(problems) avisos")
    }

    private func marks(_ analysis: Result<GrammarAnalysis, any Error>) -> [LineMark] {
        guard case .failure(let error) = analysis, let e = error as? EBNFError else { return [] }
        let line = app.progress.grammar.prefix(e.offset).reduce(1) { $1 == "\n" ? $0 + 1 : $0 }
        return [LineMark(line: line, message: e.message)]
    }

    private func message(_ error: any Error) -> String {
        guard let e = error as? EBNFError else { return error.localizedDescription }
        let line = app.progress.grammar.prefix(e.offset).reduce(1) { $1 == "\n" ? $0 + 1 : $0 }
        return "Linha \(line): \(e.message)"
    }
}

/// Os achados da análise, cada um com o que significa para as técnicas.
private struct AnalysisPanel: View {
    let analysis: GrammarAnalysis

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LabelText("Análise")
            finding(
                ok: analysis.leftRecursive.isEmpty,
                title: analysis.leftRecursive.isEmpty ? "Sem recursão à esquerda" : "Recursão à esquerda em " + names(analysis.leftRecursive),
                detail: analysis.leftRecursive.isEmpty
                    ? "A descida recursiva consegue seguir esta gramática na bancada."
                    : "Uma função que chama a si mesma antes de consumir qualquer token nunca termina: a descida recursiva entra em laço. Pratt e LR(1) não se importam. Para a descida, troque <code>expr = expr \"+\" termo | termo</code> por <code>expr = termo { \"+\" termo }</code>."
            )
            finding(
                ok: analysis.undefined.isEmpty,
                title: analysis.undefined.isEmpty ? "Todos os nomes definidos" : "Usados sem definição: " + names(analysis.undefined),
                detail: analysis.undefined.isEmpty ? "Cada não terminal usado tem a sua regra." : "O parser não teria função para chamar nesses pontos."
            )
            finding(
                ok: analysis.unreachable.isEmpty,
                title: analysis.unreachable.isEmpty ? "Todas as regras alcançáveis" : "Nunca alcançadas: " + names(analysis.unreachable),
                detail: analysis.unreachable.isEmpty ? "Partindo de <code>\(analysis.rules.first?.name ?? "")</code>, toda regra é usada." : "Nenhum caminho a partir da primeira regra chega até elas; é código morto."
            )
            if !analysis.nullable.isEmpty {
                finding(
                    ok: true,
                    title: "Podem não ler nada: " + names(analysis.nullable.sorted()),
                    detail: "Regras anuláveis deixam passar o símbolo seguinte, e por isso contam na busca por recursão à esquerda."
                )
            }
        }
    }

    private func names(_ list: [String]) -> String { list.joined(separator: ", ") }

    private func finding(ok: Bool, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(ok ? Theme.pass : Theme.warn)
                .font(.system(size: 14))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.text)
                RichTextView(html: detail, size: 12.5, color: Theme.secondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.hairline))
    }
}

struct GrammarInspector: View {
    @Environment(Navigator.self) private var nav

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                RichTextView(html: """
                <p>Esta é a gramática da bancada, em EBNF. Cada regra diz como um nome se escreve em termos de outros nomes e de terminais entre aspas.</p>
                <p>A versão original é recursiva à esquerda de propósito: é o jeito mais direto de dizer que <code>8 - 3 - 2</code> agrupa pela esquerda, e é exatamente o que derruba a descida recursiva. Reescreva com repetição e volte à bancada para ver a descida funcionar.</p>
                """)
                LabelText("Notação").padding(.top, 4)
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 7) {
                    row("a = … ;", "define a regra a")
                    row("a b", "a seguido de b")
                    row("a | b", "a ou b")
                    row("[ a ]", "a opcional")
                    row("{ a }", "a zero ou mais vezes")
                    row("( a | b )", "agrupa")
                    row("\"x\"", "o terminal x")
                    row("\"0\"..\"9\"", "um caractere da faixa")
                    row("(* … *)", "comentário")
                }
                LabelText("Para ler mais").padding(.top, 4)
                Button("Gramáticas") { nav.go(.chapter("gramaticas")) }.buttonStyle(.link)
                Button("Descida recursiva") { nav.go(.chapter("descida-recursiva")) }.buttonStyle(.link)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
    }

    private func row(_ notation: String, _ meaning: String) -> some View {
        GridRow {
            Text(notation).font(.system(size: 12, design: .monospaced)).foregroundStyle(TokenPalette.keyword)
            Text(meaning).font(.system(size: 13, design: .serif)).foregroundStyle(Theme.prose)
        }
    }
}
