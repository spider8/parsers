import ParsersCore
import SwiftUI

// Peças comuns aos diagramas de parser por tabela (LL(1), LR e conflitos): os símbolos da pilha e
// as células das tabelas de análise.

enum GrammarSymbol {
    /// A categoria de cor de um símbolo de gramática, como `termKind` do guia.
    static func kind(_ symbol: String, nonterminal: Bool) -> String {
        if nonterminal { return "nt" }
        switch symbol {
        case "num", "n": return "num"
        case "$": return "eof"
        case "+", "-", "*", "/", "^": return "op"
        default: return "punct"
        }
    }
}

/// Um símbolo na pilha do parser. Nas pilhas LR leva o estado à esquerda.
struct StackSymbolChip: View {
    let symbol: String?
    let kind: String
    var state: Int?
    var isTop = false

    var body: some View {
        let color = KindColor.of(kind)
        HStack(spacing: 6) {
            if let state {
                Text("\(state)")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
                if symbol != nil {
                    Rectangle().fill(Theme.hairline).frame(width: 1, height: 14)
                }
            }
            if let symbol {
                Text(symbol)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(color)
            }
        }
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(color.opacity(0.5)))
        .overlay {
            if isTop {
                RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.link, lineWidth: 2).padding(-3)
            }
        }
    }
}

/// Uma célula das tabelas de análise. As linhas da grade são o contorno de cada célula, então
/// a grade em volta precisa de espaçamento zero.
struct ParseTableCellView: View {
    enum Tone { case body, empty, header, group, axis, hot, warm }

    let text: String
    var tone: Tone = .body
    /// A cor do conteúdo no corpo da tabela (shift, reduce, goto...).
    var color: Color = Theme.text
    var bold = false

    static let rule = Color.adaptive(dark: 0x3A3B41, light: 0xD4D6DC, darkHC: 0x7A7C85, lightHC: 0x7A7C85)

    var body: some View {
        Text(text)
            .font(.system(size: tone == .group ? 9.5 : 11.5, weight: weight, design: .monospaced))
            .tracking(tone == .group ? 1 : 0)
            .monospacedDigit()
            .foregroundStyle(foreground)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(background)
            .overlay(Rectangle().stroke(Self.rule, lineWidth: 1))
    }

    private var weight: Font.Weight {
        if bold || tone == .hot { return .bold }
        switch tone {
        case .header, .group, .axis: return .semibold
        default: return .regular
        }
    }

    private var foreground: Color {
        switch tone {
        case .body, .warm: color
        case .empty: Theme.tertiary.opacity(0.6)
        case .header, .group: Theme.secondary
        case .axis: Theme.link
        case .hot: Theme.onLink
        }
    }

    private var background: Color {
        switch tone {
        case .body, .empty: .clear
        case .header, .group: Theme.fill
        case .axis: Theme.link.opacity(0.14)
        case .hot: Theme.link
        case .warm: Theme.link.opacity(0.22)
        }
    }
}

extension View {
    /// Coloca uma tabela de análise numa caixa que rola na horizontal quando não cabe.
    func scrollingTable() -> some View {
        ScrollView(.horizontal) { self.padding(1) }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }
}
