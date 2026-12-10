import ParsersCore
import SwiftUI

/// "Laboratório de precedência": mexer no nível e na associatividade de cada operador e ver a
/// árvore se reorganizar sem mudar o parser.
struct PrattLab: View {
    @Environment(AppModel.self) private var app
    @State private var table = OperatorTable.standard
    @State private var source = "1 + 2 * 3 ^ 2 ^ 2 - 4"
    @State private var showTrace = false

    var body: some View {
        let run = app.engine.pratt(source, operators: table)
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                DemoPanel {
                    HStack {
                        PanelLabel("Tabela de operadores")
                        Spacer()
                        Button("Restaurar padrão") { table = .standard }
                            .controlSize(.small)
                            .disabled(table == .standard)
                    }
                    OperatorTableEditor(table: $table)
                }
                .frame(width: 330)

                DemoPanel {
                    PanelLabel("Expressão")
                    DemoInput(text: $source, label: "Expressão")
                    PanelLabel("Forças em volta de cada operador")
                    TokenStrip(tokens: run.tokens.filter { $0.type != .eof }) { i, token in
                        caption(i, token, tokens: run.tokens)
                    }
                    PanelLabel("Agrupamento resultante")
                    if let paren = run.parenthesized {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(paren)
                                .font(.system(size: 15, weight: .semibold, design: .monospaced))
                                .foregroundStyle(Theme.text)
                            if let value = run.value {
                                Text("= \(value)")
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(Theme.secondary)
                            }
                        }
                        .textSelection(.enabled)
                    } else {
                        Text("sem agrupamento: a entrada tem erro de sintaxe")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.secondary)
                    }
                }
            }

            if let tree = run.tree {
                TreeView(roots: [tree])
            } else if let error = run.error {
                ErrorCaret(source: source, error: error).styled()
            }

            DisclosureGroup(isExpanded: $showTrace) {
                Text(traceText(run))
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Theme.prose)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .inset()
            } label: {
                Text("Ver o rastro das chamadas de expr()")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture { withAnimation { showTrace.toggle() } }
                    .accessibilityAddTraits(.isButton)
            }
            .font(.system(size: 12))
            .foregroundStyle(Theme.secondary)
        }
    }

    private func caption(_ i: Int, _ token: GuideToken, tokens: [GuideToken]) -> String? {
        guard token.type == .op else { return nil }
        let prev = i > 0 ? tokens[i - 1] : nil
        let prefix = token.text == "-" && (prev == nil || prev!.type == .op || prev!.type == .lparen)
        if prefix { return "prefixo · \(OperatorTable.prefixPower)" }
        guard let bp = table.bindingPower(token.text) else { return nil }
        return "\(bp.left) · \(bp.right)"
    }

    private func traceText(_ run: PrattRun) -> String {
        var lines = run.log.map { String(repeating: "  ", count: $0.depth) + $0.text }
        if let error = run.error { lines.append("erro: " + RichText.plain(error.message)) }
        return lines.joined(separator: "\n")
    }
}

struct OperatorTableEditor: View {
    @Binding var table: OperatorTable

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
            GridRow {
                ForEach(["Op.", "Nível", "Associa à", "Forças"], id: \.self) {
                    Text($0.uppercased()).font(Theme.label(9)).foregroundStyle(Theme.tertiary)
                }
            }
            ForEach(OperatorTable.operators, id: \.self) { op in
                let entry = table.entries[op]!
                GridRow {
                    Text(op)
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .foregroundStyle(TokenPalette.op)
                    Stepper(value: level(op), in: 1...5) {
                        Text("\(entry.lvl)").font(.system(size: 13, design: .monospaced)).frame(width: 14)
                    }
                    .accessibilityLabel("Nível de \(op)")
                    Picker("Associatividade de \(op)", selection: assoc(op)) {
                        Text("esq.").tag("L")
                        Text("dir.").tag("R")
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 92)
                    let bp = table.bindingPower(op)!
                    Text("\(bp.left) · \(bp.right)")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                }
            }
        }
        .controlSize(.small)
    }

    private func level(_ op: String) -> Binding<Int> {
        Binding(get: { table.entries[op]!.lvl }, set: { table.entries[op]!.lvl = $0 })
    }

    private func assoc(_ op: String) -> Binding<String> {
        Binding(get: { table.entries[op]!.assoc }, set: { table.entries[op]!.assoc = $0 })
    }
}
