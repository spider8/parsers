import ParsersCore
import SwiftUI

/// "Da fila à árvore": a declaração `let total = preco * (1 + taxa);` vira caracteres, tokens,
/// tokens sem espaços e, por fim, uma árvore. No original o texto de cada etapa passa com a
/// rolagem; aqui as etapas são botões, e o texto da escolhida fica ao lado da figura.
struct JourneyDemo: View {
    let demo: GuideDemo
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stage = 1

    private static let status = [
        "31 caracteres, um depois do outro",
        "11 tokens e 7 espaços",
        "11 tokens: é isso que o parser recebe",
        "1 árvore com 7 nós",
        "4 tokens não viraram nó: = ( ) ;",
    ]

    var body: some View {
        let steps = demo.steps ?? []
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 12) {
                CharacterRow(stage: stage)
                Legend()
                    .opacity(stage == 1 ? 0 : 1)
                TreeView(roots: (try? app.engine.journeyTree()).map { [$0] } ?? [], minHeight: 236)
                    .opacity(stage <= 3 ? 0.07 : 1)
                    .offset(y: stage <= 3 ? 8 : 0)
                    .accessibilityLabel("AST da declaração: VariableDeclaration com o identificador total e uma multiplicação de preco pela soma de 1 e taxa")
                    .accessibilityHidden(stage <= 3)
                Text(Self.status[stage - 1])
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(Theme.prose)
                    .contentTransition(.opacity)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 4) {
                    ForEach(1...5, id: \.self) { s in
                        Button("\(s)") { stage = s }
                            .buttonStyle(StageButtonStyle(selected: s == stage))
                            .accessibilityLabel("Etapa \(s)")
                            .accessibilityAddTraits(s == stage ? .isSelected : [])
                    }
                }
                if steps.indices.contains(stage - 1) {
                    RichTextView(html: Self.withoutNumber(steps[stage - 1]), size: 14)
                        .id(stage)
                        .transition(.opacity)
                }
            }
            .frame(width: 250, alignment: .leading)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: stage)
    }

    /// O título de cada etapa traz o número num <span>; aqui o número já está no botão.
    private static func withoutNumber(_ html: String) -> String {
        html.replacing(/<span>\d+<\/span>/, with: "")
    }
}

/// Os 31 caracteres da linha. Cada pedaço ocupa a largura proporcional ao seu tamanho; da
/// etapa 3 em diante os espaços encolhem, e na 5 a pontuação que não virou nó fica riscada.
private struct CharacterRow: View {
    let stage: Int

    private struct Part {
        let text: String
        /// Categoria do token, ou nil para espaço.
        let kind: String?
        /// Token que não vira nó na árvore.
        var gone = false
    }

    private static let parts = [
        Part(text: "let", kind: "kw"), Part(text: " ", kind: nil), Part(text: "total", kind: "id"), Part(text: " ", kind: nil),
        Part(text: "=", kind: "op", gone: true), Part(text: " ", kind: nil), Part(text: "preco", kind: "id"), Part(text: " ", kind: nil),
        Part(text: "*", kind: "op"), Part(text: " ", kind: nil), Part(text: "(", kind: "punct", gone: true), Part(text: "1", kind: "num"),
        Part(text: " ", kind: nil), Part(text: "+", kind: "op"), Part(text: " ", kind: nil), Part(text: "taxa", kind: "id"),
        Part(text: ")", kind: "punct", gone: true), Part(text: ";", kind: "punct", gone: true),
    ]

    var body: some View {
        GeometryReader { geo in
            let weights = Self.parts.map { $0.kind == nil && stage >= 3 ? 0.35 : CGFloat($0.text.count) }
            let unit = geo.size.width / weights.reduce(0, +)
            HStack(spacing: 0) {
                ForEach(Self.parts.indices, id: \.self) { i in
                    cells(Self.parts[i])
                        .frame(width: weights[i] * unit)
                }
            }
        }
        .frame(height: 34)
        .accessibilityElement()
        .accessibilityLabel("let total = preco * (1 + taxa);")
    }

    private func cells(_ part: Part) -> some View {
        let color = part.kind.map(KindColor.of) ?? Theme.text
        let grouped = stage >= 2 && part.kind != nil
        return HStack(spacing: 0) {
            ForEach(Array(part.text.enumerated()), id: \.offset) { _, char in
                Text(char == " " ? "·" : String(char))
                    .strikethrough(stage == 5 && part.gone)
                    .foregroundStyle(cellColor(part, color: color))
                    .fixedSize()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay {
                        if stage == 1 { Rectangle().strokeBorder(Color.white.opacity(0.1)) }
                    }
                    .clipped()
            }
        }
        .font(.system(size: 14, weight: .semibold, design: .monospaced))
        .background(grouped ? color.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(grouped ? color.opacity(0.55) : .clear))
        .opacity(stage == 5 && part.gone ? 0.3 : 1)
    }

    private func cellColor(_ part: Part, color: Color) -> Color {
        if part.kind == nil { return stage == 1 ? Color(hex: 0x445068) : .clear }
        return stage == 1 ? Theme.text : color
    }
}

private struct Legend: View {
    private static let items = [
        ("palavra-chave", "kw"), ("identificador", "id"), ("número", "num"), ("operador", "op"), ("pontuação", "punct"),
    ]

    var body: some View {
        FlowLayout(spacing: 14) {
            ForEach(Self.items, id: \.0) { label, kind in
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(KindColor.of(kind))
                        .frame(width: 9, height: 9)
                    Text(label)
                }
            }
        }
        .font(.system(size: 10.5, design: .monospaced))
        .foregroundStyle(Theme.secondary)
        .accessibilityHidden(true)
    }
}

/// Os botões numerados de etapa, como `.stage-nav` do guia.
private struct StageButtonStyle: ButtonStyle {
    var selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .foregroundStyle(selected ? Color(hex: 0x0A0E16) : Theme.secondary)
            .frame(width: 24, height: 24)
            .background(selected ? Theme.link : Theme.panel.opacity(configuration.isPressed ? 0.6 : 1), in: Circle())
            .overlay(Circle().strokeBorder(selected ? Theme.link : Color(hex: 0x445068)))
            .contentShape(Circle())
    }
}
