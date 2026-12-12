import ParsersCore
import SwiftUI

/// "Parser LR, passo a passo": pilha de estados e símbolos, as árvores que crescem das folhas
/// para a raiz, os itens do estado no topo e as tabelas ACTION e GOTO.
struct LRDemo: View {
    @Environment(AppModel.self) private var app
    @State private var source = "1 + 2 * 3"
    @State private var step = 0

    var body: some View {
        if let lr = app.engine.slrTables() {
            content(lr)
        }
    }

    private func content(_ lr: SLRTables) -> some View {
        let trace = app.engine.lrTrace(source)
        let current = trace.steps.indices.contains(step) ? trace.steps[step] : trace.steps.last
        return VStack(alignment: .leading, spacing: 14) {
            DemoInput(text: $source, presets: ["1 + 2 * 3", "(1 + 2) * 3", "1 + * 2"], label: app.l("LR parser input", "Entrada do parser LR"))
            if let current {
                StepperBar(index: $step, count: trace.steps.count, message: current.msg, kind: current.type)
                HStack(alignment: .top, spacing: 14) {
                    DemoPanel {
                        PanelLabel(app.l("Input", "Entrada"))
                        TokenStrip(tokens: trace.tokens, position: current.pos)
                    }
                    DemoPanel {
                        PanelLabel(app.l("Stack", "Pilha"), note: app.l("state and symbol; top is on the right", "estado e símbolo; o topo fica à direita"))
                        FlowLayout(spacing: 4) {
                            ForEach(Array(current.stack.enumerated()), id: \.offset) { i, entry in
                                StackSymbolChip(
                                    symbol: entry.sym,
                                    kind: entry.sym.map { GrammarSymbol.kind($0, nonterminal: lr.nonterminals.contains($0)) } ?? "eof",
                                    state: entry.state,
                                    isTop: i == current.stack.count - 1
                                )
                            }
                        }
                        .frame(minHeight: 40, alignment: .topLeading)
                    }
                }
                DemoPanel {
                    PanelLabel(app.l("Trees on stack", "Árvores na pilha"), note: app.l("one per stacked symbol", "uma por símbolo empilhado"))
                    TreeView(
                        roots: current.roots,
                        fresh: Set([current.fresh?.id].compactMap { $0 }),
                        empty: app.l("empty stack: no stacked symbols", "pilha vazia: nenhum símbolo empilhado"),
                        minHeight: 190
                    )
                }
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 14) {
                        itemsPanel(lr, state: current.state)
                        tablesPanel(lr, step: current, scrolls: false)
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        itemsPanel(lr, state: current.state)
                        tablesPanel(lr, step: current, scrolls: true)
                    }
                }
            }
        }
        .onChange(of: source) { step = 0 }
    }

    private func itemsPanel(_ lr: SLRTables, state: Int) -> some View {
        DemoPanel {
            PanelLabel(app.l("Items of state \(state)", "Itens do estado \(state)"))
            VStack(alignment: .leading, spacing: 3) {
                ForEach(lr.states[state], id: \.self) { item in
                    Text(itemText(lr, item))
                }
            }
            .frame(minHeight: 140, alignment: .topLeading)
            PanelLabel(app.l("Rules", "Regras"))
            VStack(alignment: .leading, spacing: 3) {
                ForEach(1..<lr.rules.count, id: \.self) { i in
                    Text("\(i). \(lr.rules[i].text)")
                }
            }
            .font(.system(size: 12, design: .monospaced))
            .foregroundStyle(Theme.prose)
        }
        .frame(minWidth: 190)
    }

    /// "A → α • β", com o ponto destacado e o item completo na cor do reduce.
    private func itemText(_ lr: SLRTables, _ item: SLRTables.Item) -> AttributedString {
        let rule = lr.rules[item.rule]
        var rhs = rule.rhs
        rhs.insert("•", at: item.dot)
        let complete = lr.isComplete(item)
        var text = AttributedString("\(rule.lhs) → \(rhs.joined(separator: " "))")
        text.foregroundColor = complete ? TokenPalette.op : Theme.text
        text.font = .system(size: 12, weight: complete ? .semibold : .regular, design: .monospaced)
        if let dot = text.range(of: "•") {
            text[dot].foregroundColor = Theme.link
            text[dot].font = .system(size: 12, weight: .heavy, design: .monospaced)
        }
        return text
    }

    @ViewBuilder
    private func tablesPanel(_ lr: SLRTables, step: LRStep, scrolls: Bool) -> some View {
        let table = LRTableGrid(tables: lr, cell: step.cell, gotoCell: step.gotoCell)
        DemoPanel {
            PanelLabel(app.l("Tables", "Tabelas"), note: app.l("row: top state · column: next token", "linha: estado no topo · coluna: próximo token"))
            if scrolls { table.scrollingTable() } else { table.padding(1) }
        }
        .fixedSize(horizontal: !scrolls, vertical: false)
    }
}

/// ACTION e GOTO lado a lado, uma linha por estado. A célula de ACTION consultada fica cheia; a
/// de GOTO usada depois de um reduce, tingida.
private struct LRTableGrid: View {
    @Environment(AppModel.self) private var app
    let tables: SLRTables
    let cell: ParseTableCell<Int>
    let gotoCell: ParseTableCell<Int>?

    var body: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                ParseTableCellView(text: "", tone: .header)
                ParseTableCellView(text: "ACTION", tone: .group)
                    .gridCellColumns(tables.terminals.count)
                ParseTableCellView(text: "GOTO", tone: .group)
                    .gridCellColumns(tables.nonterminals.count)
            }
            GridRow {
                ParseTableCellView(text: app.l("state", "estado"), tone: .header)
                ForEach(tables.terminals + tables.nonterminals, id: \.self) {
                    ParseTableCellView(text: $0, tone: .header)
                }
            }
            ForEach(tables.states.indices, id: \.self) { s in
                GridRow {
                    ParseTableCellView(text: "\(s)", tone: cell.row == s ? .axis : .header)
                    ForEach(tables.terminals, id: \.self) { t in
                        actionCell(s, t)
                    }
                    ForEach(tables.nonterminals, id: \.self) { nt in
                        let target = tables.goto[s][nt]
                        ParseTableCellView(
                            text: target.map(String.init) ?? "·",
                            tone: gotoCell == ParseTableCell(row: s, column: nt) ? .warm : target == nil ? .empty : .body,
                            color: TokenPalette.nonterminal
                        )
                    }
                }
            }
        }
        .fixedSize()
        .animation(.easeOut(duration: 0.15), value: cell)
    }

    private func actionCell(_ s: Int, _ t: String) -> ParseTableCellView {
        let action = tables.action[s][t]
        let hot = cell == ParseTableCell(row: s, column: t)
        let color: Color = switch action?.type {
        case .shift: TokenPalette.identifier
        case .reduce: TokenPalette.op
        case .accept: Theme.pass
        case nil: Theme.text
        }
        return ParseTableCellView(
            text: action?.label ?? "·",
            tone: hot ? .hot : action == nil ? .empty : .body,
            color: color,
            bold: action?.type == .accept
        )
    }
}
