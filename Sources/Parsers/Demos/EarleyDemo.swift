import ParsersCore
import SwiftUI

/// "Conjuntos de Earley para S → S "+" S | n": os tokens intercalados com as posições, e os
/// itens do conjunto da posição escolhida.
struct EarleyDemo: View {
    @Environment(AppModel.self) private var app
    @State private var source = "n + n + n"
    /// nil até o primeiro clique: vale a posição que o original abre, o fim ou o conjunto vazio.
    @State private var picked: Int?

    private static let presets = ["n + n + n", "n + n", "n + + n"]

    var body: some View {
        let run = app.engine.earley(source)
        let position = min(picked ?? run.initialPosition, run.words.count)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                LabelText(app.l("input", "entrada"))
                ForEach(Self.presets, id: \.self) { preset in
                    Button(preset) {
                        source = preset
                        picked = nil
                    }
                    .buttonStyle(ChipStyle(selected: preset == source))
                }
            }

            HStack(spacing: 4) {
                ForEach(0...run.words.count, id: \.self) { k in
                    Button("\(k)") { picked = k }
                        .buttonStyle(PositionStyle(selected: k == position))
                        .accessibilityLabel(app.l("Set at position \(k)", "Conjunto da posição \(k)"))
                    if k < run.words.count {
                        let word = run.words[k]
                        TokenChip(
                            text: word,
                            caption: word == "n" ? "NUM" : "OP",
                            color: word == "n" ? TokenPalette.number : TokenPalette.op,
                            state: k < position ? .done : .normal
                        )
                    }
                }
            }

            let items = run.sets.indices.contains(position) ? run.sets[position] : []
            VStack(alignment: .leading, spacing: 4) {
                if items.isEmpty {
                    Text(app.l(
                        "Empty set. No hypothesis survived this far: the previous token is a syntax error.",
                        "Conjunto vazio. Nenhuma hipótese sobreviveu até aqui: o token anterior é um erro de sintaxe."
                    ))
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                }
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    EarleyItemRow(item: item, final: run.isFinal(item, at: position))
                }
            }
            .frame(minHeight: 190, alignment: .top)

            Text(verdict(run, position: position))
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .animation(.easeOut(duration: 0.15), value: position)
    }

    private func verdict(_ run: EarleyRun, position: Int) -> AttributedString {
        let head = app.l(
            "Position \(position) of \(run.words.count). The input is ",
            "Posição \(position) de \(run.words.count). A entrada é "
        )
        let markdown = if run.accepted {
            head + app.l(
                "**accepted**: the final set contains `S → … •` with origin 0.",
                "**aceita**: o último conjunto contém `S → … •` com origem 0."
            )
        } else if let empty = run.firstEmptySet {
            head + app.l(
                "**rejected**: set \(empty) is empty.",
                "**rejeitada**: o conjunto \(empty) ficou vazio."
            )
        } else {
            head + app.l(
                "**rejected**: no complete item with origin 0 in the final set.",
                "**rejeitada**: nenhum item completo com origem 0 no último conjunto."
            )
        }
        return (try? AttributedString(markdown: markdown)) ?? AttributedString(markdown)
    }
}

private struct EarleyItemRow: View {
    @Environment(AppModel.self) private var app
    let item: EarleyItem
    let final: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(production)
                    .foregroundStyle(Theme.text)
                if final {
                    Text(app.l("ACCEPTED", "ACEITA"))
                        .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(Theme.pass)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .overlay(Capsule().strokeBorder(Theme.pass))
                }
            }
            Spacer(minLength: 0)
            // Só no item completo a contagem quer dizer árvores; numa previsão repetida ela confunde.
            let ways = item.ways > 1 && item.dot == item.rhs.count
                ? app.l("\(item.ways) paths · ", "\(item.ways) caminhos · ")
                : ""
            Text(ways + app.l("origin \(item.origin)", "origem \(item.origin)"))
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(Theme.secondary)
            Text(item.why.label(for: app.language).uppercased())
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .tracking(0.6)
                .foregroundStyle(reasonColor)
                .frame(minWidth: 64, alignment: .trailing)
        }
        .font(.system(size: 12.5, design: .monospaced))
        .lineLimit(1)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(final ? Theme.pass.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(final ? Theme.pass : Theme.hairline))
        .accessibilityElement(children: .combine)
    }

    /// `S → S + • S`, com o ponto destacado.
    private var production: AttributedString {
        var out = AttributedString(item.lhs + " →")
        for (i, symbol) in (item.rhs.map(Optional.some) + [nil]).enumerated() {
            if i == item.dot {
                var dot = AttributedString(" •")
                dot.foregroundColor = Theme.link
                dot.font = .system(size: 12.5, weight: .heavy, design: .monospaced)
                out += dot
            }
            if let symbol { out += AttributedString(" " + symbol) }
        }
        return out
    }

    private var reasonColor: Color {
        switch item.why {
        case .predict: TokenPalette.keyword
        case .scan: TokenPalette.identifier
        case .complete: TokenPalette.op
        case .start: Theme.secondary
        }
    }
}

/// Os botões redondos das posições, preenchidos quando escolhidos.
private struct PositionStyle: ButtonStyle {
    let selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
            .foregroundStyle(selected ? Theme.onLink : Theme.prose)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(minWidth: 30)
            .background(selected ? Theme.link : configuration.isPressed ? Theme.fillHover : Theme.fill, in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? Theme.link : Theme.edge))
            .contentShape(Capsule())
    }
}
