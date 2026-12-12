import ParsersCore
import SwiftUI

/// "Três estratégias para o mesmo arquivo": a mesma fonte com dois erros vista por um parser
/// que para, um que entra em modo pânico e um resiliente.
struct ErrorRecoveryDemo: View {
    @Environment(AppModel.self) private var app
    @State private var selection = 2

    var body: some View {
        let strategies = ErrorRecoveryStrategy.all(for: app.language)
        let strategy = strategies[selection]
        VStack(alignment: .leading, spacing: 14) {
            Picker(app.l("Strategy", "Estratégia"), selection: $selection) {
                ForEach(strategies) { Text($0.name).tag($0.id) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()

            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    PanelLabel(app.l("Source", "Fonte"))
                    Text(source(strategy.source))
                        .font(.system(size: 13.5, design: .monospaced))
                        .lineSpacing(6)
                        .foregroundStyle(Theme.text)
                        .textSelection(.enabled)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .inset()
                    PanelLabel(app.l("Diagnostics", "Diagnósticos"))
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(strategy.diagnostics, id: \.self) { line in
                            Text(line)
                        }
                    }
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Theme.fail)
                    .textSelection(.enabled)
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)

                DashedRule()
                    .stroke(Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .frame(width: 1)

                VStack(alignment: .leading, spacing: 8) {
                    PanelLabel(app.l("Produced tree", "Árvore produzida"))
                    TreeView(
                        roots: strategy.tree.map { [$0] } ?? [],
                        empty: app.l(
                            "No tree: parsing stopped at the first error.",
                            "Nenhuma árvore: a análise foi interrompida no primeiro erro."
                        ),
                        minHeight: 260
                    )
                    .accessibilityLabel(app.l(
                        "Tree produced by the selected strategy",
                        "Árvore produzida pela estratégia selecionada"
                    ))
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("▸")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(Theme.link)
                Text(strategy.note)
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.prose)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .inset()
        }
        .animation(.easeOut(duration: 0.15), value: selection)
    }

    /// Erro sublinhado, descartado riscado, não analisado apagado, como as classes bad, skip e
    /// off do original.
    private func source(_ runs: [ErrorRecoveryStrategy.Run]) -> AttributedString {
        var out = AttributedString()
        for run in runs {
            var piece = AttributedString(run.text)
            switch run.mark {
            case .bad:
                piece.swiftUI.underlineStyle = Text.LineStyle(pattern: .solid, color: Theme.fail)
            case .skipped:
                piece.swiftUI.strikethroughStyle = Text.LineStyle(pattern: .solid, color: Theme.fail)
                piece.swiftUI.foregroundColor = Theme.secondary
            case .unread:
                piece.swiftUI.foregroundColor = Theme.text.opacity(0.35)
            case nil:
                break
            }
            out += piece
        }
        return out
    }
}

private struct DashedRule: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.midX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        }
    }
}
