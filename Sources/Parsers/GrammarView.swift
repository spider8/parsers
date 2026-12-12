import ParsersCore
import SwiftUI

/// O calc.gram que a bancada usa: editável, analisado a cada tecla e desenhado como diagramas.
struct GrammarView: View {
    @Environment(AppModel.self) private var app
    @Environment(Navigator.self) private var nav

    var body: some View {
        @Bindable var progress = app.progress
        let analysis = app.grammarAnalysis
        let defaultGrammar = CalcGrammar.source(for: app.language)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Eyebrow(app.l("Build your parser", "Construa seu parser"), color: Catalog.item(for: .grammar, language: app.language)?.section.color ?? Theme.link)
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(CalcGrammar.fileName)
                            .font(Theme.pageTitle)
                            .foregroundStyle(Theme.text)
                        Text(app.grammarSummary)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    CodeEditor(text: $progress.grammar, language: .ebnf, marks: marks(analysis))
                        .frame(height: 210)
                        .background(Theme.panel)
                        .clipShape(.rect(cornerRadius: Theme.insetRadius))
                        .overlay(RoundedRectangle(cornerRadius: Theme.insetRadius).strokeBorder(Theme.hairline))
                    HStack(spacing: 10) {
                        Button(app.l("Restore original", "Restaurar o original")) { progress.grammar = defaultGrammar }
                            .disabled(progress.grammar == defaultGrammar)
                        Button(app.l("Open in bench", "Abrir na bancada")) { nav.go(.bench) }
                        Spacer()
                        Text(app.l("Saved automatically.", "Salvo automaticamente.")).font(.system(size: 11)).foregroundStyle(Theme.secondary)
                    }
                    .controlSize(.small)
                }

                switch analysis {
                case .success(let result):
                    AnalysisPanel(analysis: result)
                    VStack(alignment: .leading, spacing: 10) {
                        LabelText(app.l("Syntax diagrams", "Diagramas de sintaxe"))
                        GrammarPanel(grammar: progress.grammar)
                    }
                case .failure(let error):
                    Label(message(error), systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.fail)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .tinted(Theme.fail)
                }
            }
            .frame(maxWidth: 820, alignment: .leading)
            .padding(.horizontal, 44)
            .padding(.top, 30)
            .padding(.bottom, 60)
            .frame(maxWidth: .infinity)
        }
    }

    private func marks(_ analysis: Result<GrammarAnalysis, any Error>) -> [LineMark] {
        guard case .failure(let error) = analysis, let e = error as? EBNFError else { return [] }
        let line = app.progress.grammar.prefix(e.offset).reduce(1) { $1 == "\n" ? $0 + 1 : $0 }
        return [LineMark(line: line, message: e.message)]
    }

    private func message(_ error: any Error) -> String {
        guard let e = error as? EBNFError else { return error.localizedDescription }
        let line = app.progress.grammar.prefix(e.offset).reduce(1) { $1 == "\n" ? $0 + 1 : $0 }
        return app.l("Line \(line): \(e.message)", "Linha \(line): \(e.message)")
    }
}

/// Analysis findings, each with what it means for the parsing techniques.
private struct AnalysisPanel: View {
    @Environment(AppModel.self) private var app
    let analysis: GrammarAnalysis

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LabelText(app.l("Analysis", "Análise"))
            finding(
                ok: analysis.leftRecursive.isEmpty,
                title: analysis.leftRecursive.isEmpty
                    ? app.l("No left recursion", "Sem recursão à esquerda")
                    : app.l("Left recursion in ", "Recursão à esquerda em ") + names(analysis.leftRecursive),
                detail: analysis.leftRecursive.isEmpty
                    ? app.l("Recursive descent can follow this grammar in the bench.", "A descida recursiva consegue seguir esta gramática na bancada.")
                    : app.l(
                        "A function that calls itself before consuming any token never terminates: recursive descent loops forever. Pratt and LR(1) don't mind. For descent, replace <code>expr = expr \"+\" term | term</code> with <code>expr = term { \"+\" term }</code>.",
                        "Uma função que chama a si mesma antes de consumir qualquer token nunca termina: a descida recursiva entra em laço. Pratt e LR(1) não se importam. Para a descida, troque <code>expr = expr \"+\" termo | termo</code> por <code>expr = termo { \"+\" termo }</code>."
                    )
            )
            finding(
                ok: analysis.undefined.isEmpty,
                title: analysis.undefined.isEmpty
                    ? app.l("All names defined", "Todos os nomes definidos")
                    : app.l("Used without definition: ", "Usados sem definição: ") + names(analysis.undefined),
                detail: analysis.undefined.isEmpty
                    ? app.l("Every referenced nonterminal has its own rule.", "Cada não terminal usado tem a sua regra.")
                    : app.l("The parser would have no function to call at those points.", "O parser não teria função para chamar nesses pontos.")
            )
            finding(
                ok: analysis.unreachable.isEmpty,
                title: analysis.unreachable.isEmpty
                    ? app.l("All rules reachable", "Todas as regras alcançáveis")
                    : app.l("Never reached: ", "Nunca alcançadas: ") + names(analysis.unreachable),
                detail: analysis.unreachable.isEmpty
                    ? app.l("Starting from <code>\(analysis.rules.first?.name ?? "")</code>, every rule is used.", "Partindo de <code>\(analysis.rules.first?.name ?? "")</code>, toda regra é usada.")
                    : app.l("No path from the first rule reaches them; they are dead code.", "Nenhum caminho a partir da primeira regra chega até elas; é código morto.")
            )
            if !analysis.nullable.isEmpty {
                finding(
                    ok: true,
                    title: app.l("Can match empty: ", "Podem não ler nada: ") + names(analysis.nullable.sorted()),
                    detail: app.l(
                        "Nullable rules let the next symbol pass through, so they count when checking for left recursion.",
                        "Regras anuláveis deixam passar o símbolo seguinte, e por isso contam na busca por recursão à esquerda."
                    )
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
        .card()
    }
}

struct GrammarInspector: View {
    @Environment(AppModel.self) private var app
    @Environment(Navigator.self) private var nav

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                RichTextView(html: app.l(
                    """
                    <p>This is the workbench grammar, in EBNF. Each rule defines a name in terms of other names and quoted terminals.</p>
                    <p>The original version is intentionally left-recursive: it's the most direct way to say that <code>8 - 3 - 2</code> groups to the left, and it's precisely what breaks recursive descent. Rewrite it with repetition and return to the bench to see descent work.</p>
                    """,
                    """
                    <p>Esta é a gramática da bancada, em EBNF. Cada regra diz como um nome se escreve em termos de outros nomes e de terminais entre aspas.</p>
                    <p>A versão original é recursiva à esquerda de propósito: é o jeito mais direto de dizer que <code>8 - 3 - 2</code> agrupa pela esquerda, e é exatamente o que derruba a descida recursiva. Reescreva com repetição e volte à bancada para ver a descida funcionar.</p>
                    """
                ))
                LabelText(app.l("Notation", "Notação")).padding(.top, 4)
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 7) {
                    row("a = … ;", app.l("defines rule a", "define a regra a"))
                    row("a b", app.l("a followed by b", "a seguido de b"))
                    row("a | b", app.l("a or b", "a ou b"))
                    row("[ a ]", app.l("optional a", "a opcional"))
                    row("{ a }", app.l("a zero or more times", "a zero ou mais vezes"))
                    row("( a | b )", app.l("groups", "agrupa"))
                    row("\"x\"", app.l("terminal x", "o terminal x"))
                    row("\"0\"..\"9\"", app.l("a character in the range", "um caractere da faixa"))
                    row("(* … *)", app.l("comment", "comentário"))
                }
                LabelText(app.l("Further reading", "Para ler mais")).padding(.top, 4)
                Button(app.l("Grammars", "Gramáticas")) { nav.go(.chapter("gramaticas")) }.buttonStyle(.link)
                Button(app.l("Recursive descent", "Descida recursiva")) { nav.go(.chapter("descida-recursiva")) }.buttonStyle(.link)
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
