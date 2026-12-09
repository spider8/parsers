import ParsersCore
import SwiftUI

/// "Parser LL(1), passo a passo": a pilha, a entrada, as produções aplicadas e a tabela de
/// análise com a célula consultada em cada passo.
struct LL1Demo: View {
    @Environment(AppModel.self) private var app
    @State private var source = "1 + 2 * 3"
    @State private var step = 0

    var body: some View {
        if let ll = app.engine.ll1Grammar() {
            content(ll)
        }
    }

    private func content(_ ll: LL1Grammar) -> some View {
        let trace = app.engine.ll1Trace(source)
        let current = trace.steps.indices.contains(step) ? trace.steps[step] : trace.steps.last
        return VStack(alignment: .leading, spacing: 14) {
            DemoInput(text: $source, presets: ["1 + 2 * 3", "(1 + 2) * 3", "1 + )"], label: "Entrada do parser LL(1)")
            if let current {
                StepperBar(index: $step, count: trace.steps.count, message: current.msg, kind: current.type)
                HStack(alignment: .top, spacing: 14) {
                    DemoPanel {
                        PanelLabel("Pilha", note: "o topo fica à direita")
                        FlowLayout(spacing: 4) {
                            ForEach(Array(current.stack.enumerated()), id: \.offset) { i, symbol in
                                StackSymbolChip(
                                    symbol: symbol,
                                    kind: GrammarSymbol.kind(symbol, nonterminal: ll.isNonterminal(symbol)),
                                    isTop: i == current.stack.count - 1
                                )
                            }
                        }
                        .frame(minHeight: 40, alignment: .topLeading)
                        PanelLabel("Entrada")
                        TokenStrip(tokens: trace.tokens, position: current.pos, finished: current.type == .accept)
                    }
                    DemoPanel {
                        PanelLabel("Produções aplicadas", note: "na ordem da derivação mais à esquerda")
                        AppliedRules(rules: current.out.map { ll.rules[$0].text })
                    }
                }
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 14) {
                        tablePanel(ll, cell: current.cell, scrolls: false)
                        firstFollowPanel(ll)
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        tablePanel(ll, cell: current.cell, scrolls: true)
                        firstFollowPanel(ll)
                    }
                }
            }
        }
        .onChange(of: source) { step = 0 }
    }

    @ViewBuilder
    private func tablePanel(_ ll: LL1Grammar, cell: ParseTableCell<String>?, scrolls: Bool) -> some View {
        let table = LL1TableGrid(grammar: ll, cell: cell)
        DemoPanel {
            PanelLabel("Tabela de análise", note: "linha: topo da pilha · coluna: próximo token")
            if scrolls { table.scrollingTable() } else { table.padding(1) }
        }
        .fixedSize(horizontal: !scrolls, vertical: false)
    }

    private func firstFollowPanel(_ ll: LL1Grammar) -> some View {
        DemoPanel {
            PanelLabel("FIRST e FOLLOW")
            Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow {
                    ParseTableCellView(text: "", tone: .header)
                    ParseTableCellView(text: "FIRST", tone: .header)
                    ParseTableCellView(text: "FOLLOW", tone: .header)
                }
                ForEach(ll.nonterminals, id: \.self) { nt in
                    GridRow {
                        ParseTableCellView(text: nt, tone: .header)
                        ParseTableCellView(text: ll.firstText(nt))
                        ParseTableCellView(text: ll.followText(nt))
                    }
                }
            }
            .fixedSize()
            .padding(1)
        }
        .fixedSize(horizontal: true, vertical: false)
    }
}

/// A tabela LL(1): linha do não-terminal no topo da pilha, coluna do próximo token. A célula
/// consultada fica cheia e os seus cabeçalhos, tingidos.
private struct LL1TableGrid: View {
    let grammar: LL1Grammar
    let cell: ParseTableCell<String>?

    var body: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                ParseTableCellView(text: "", tone: .header)
                ForEach(grammar.terminals, id: \.self) { t in
                    ParseTableCellView(text: t, tone: cell?.column == t ? .axis : .header)
                }
            }
            ForEach(grammar.nonterminals, id: \.self) { nt in
                GridRow {
                    ParseTableCellView(text: nt, tone: cell?.row == nt ? .axis : .header)
                    ForEach(grammar.terminals, id: \.self) { t in
                        let rule = grammar.rule(at: nt, t)
                        let hot = cell == ParseTableCell(row: nt, column: t)
                        ParseTableCellView(
                            text: rule.map { "\(nt) → \($0.rhsText)" } ?? "·",
                            tone: hot ? .hot : rule == nil ? .empty : .body
                        )
                    }
                }
            }
        }
        .fixedSize()
        .animation(.easeOut(duration: 0.15), value: cell)
    }
}

/// As regras já aplicadas, em linha; a mais recente em destaque.
private struct AppliedRules: View {
    let rules: [String]

    var body: some View {
        Group {
            if rules.isEmpty {
                Text("nenhuma ainda")
                    .foregroundStyle(Theme.secondary)
            } else {
                FlowLayout(spacing: 14) {
                    ForEach(Array(rules.enumerated()), id: \.offset) { i, rule in
                        let last = i == rules.count - 1
                        Text(rule)
                            .fontWeight(last ? .semibold : .regular)
                            .foregroundStyle(last ? Theme.link : Theme.prose)
                    }
                }
            }
        }
        .font(.system(size: 12, design: .monospaced))
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .topLeading)
    }
}
