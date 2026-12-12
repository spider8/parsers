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

    private var status: [String] {
        [
            app.l("31 characters, one after another", "31 caracteres, um depois do outro"),
            app.l("11 tokens and 7 spaces", "11 tokens e 7 espaços"),
            app.l("11 tokens: this is what the parser receives", "11 tokens: é isso que o parser recebe"),
            app.l("1 tree with 7 nodes", "1 árvore com 7 nós"),
            app.l("4 tokens did not become nodes: = ( ) ;", "4 tokens não viraram nó: = ( ) ;"),
        ]
    }

    @State private var width: CGFloat = 720

    var body: some View {
        let steps = demo.steps ?? []
        // Na janela mínima as duas colunas não cabem lado a lado: o texto das etapas desce.
        let narrow = width < 600
        let layout = narrow ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16)) : AnyLayout(HStackLayout(alignment: .top, spacing: 20))
        layout {
            VStack(alignment: .leading, spacing: 12) {
                CharacterRow(stage: stage, language: app.language)
                Legend(language: app.language)
                    .opacity(stage == 1 ? 0 : 1)
                TreeView(roots: (try? app.engine.journeyTree()).map { [$0] } ?? [], minHeight: 236)
                    .opacity(stage <= 3 ? 0.07 : 1)
                    .offset(y: stage <= 3 ? 8 : 0)
                    .accessibilityLabel(app.l(
                        "Declaration AST: VariableDeclaration with identifier total and a multiplication of price by the sum of 1 and rate",
                        "AST da declaração: VariableDeclaration com o identificador total e uma multiplicação de preco pela soma de 1 e taxa"
                    ))
                    .accessibilityHidden(stage <= 3)
                Text(status[stage - 1])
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
                            .accessibilityLabel(app.l("Step \(s)", "Etapa \(s)"))
                            .accessibilityAddTraits(s == stage ? .isSelected : [])
                    }
                }
                if steps.indices.contains(stage - 1) {
                    RichTextView(html: Self.withoutNumber(steps[stage - 1]), size: 14)
                        .id(stage)
                        .transition(.opacity)
                }
            }
            .frame(width: narrow ? nil : 250, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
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
    let language: AppLanguage

    private struct Part {
        let text: String
        /// Categoria do token, ou nil para espaço.
        let kind: String?
        /// Token que não vira nó na árvore.
        var gone = false
    }

    private static let enParts = [
        Part(text: "let", kind: "kw"), Part(text: " ", kind: nil), Part(text: "total", kind: "id"), Part(text: " ", kind: nil),
        Part(text: "=", kind: "op", gone: true), Part(text: " ", kind: nil), Part(text: "price", kind: "id"), Part(text: " ", kind: nil),
        Part(text: "*", kind: "op"), Part(text: " ", kind: nil), Part(text: "(", kind: "punct", gone: true), Part(text: "1", kind: "num"),
        Part(text: " ", kind: nil), Part(text: "+", kind: "op"), Part(text: " ", kind: nil), Part(text: "rate", kind: "id"),
        Part(text: ")", kind: "punct", gone: true), Part(text: ";", kind: "punct", gone: true),
    ]

    private static let ptParts = [
        Part(text: "let", kind: "kw"), Part(text: " ", kind: nil), Part(text: "total", kind: "id"), Part(text: " ", kind: nil),
        Part(text: "=", kind: "op", gone: true), Part(text: " ", kind: nil), Part(text: "preco", kind: "id"), Part(text: " ", kind: nil),
        Part(text: "*", kind: "op"), Part(text: " ", kind: nil), Part(text: "(", kind: "punct", gone: true), Part(text: "1", kind: "num"),
        Part(text: " ", kind: nil), Part(text: "+", kind: "op"), Part(text: " ", kind: nil), Part(text: "taxa", kind: "id"),
        Part(text: ")", kind: "punct", gone: true), Part(text: ";", kind: "punct", gone: true),
    ]

    private var parts: [Part] {
        language == .pt ? Self.ptParts : Self.enParts
    }

    var body: some View {
        let currentParts = parts
        GeometryReader { geo in
            let weights = currentParts.map { $0.kind == nil && stage >= 3 ? 0.35 : CGFloat($0.text.count) }
            let unit = geo.size.width / weights.reduce(0, +)
            HStack(spacing: 0) {
                ForEach(currentParts.indices, id: \.self) { i in
                    cells(currentParts[i])
                        .frame(width: weights[i] * unit)
                }
            }
        }
        .frame(height: 34)
        .accessibilityElement()
        .accessibilityLabel(language.pick("let total = price * (1 + rate);", "let total = preco * (1 + taxa);"))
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
                        if stage == 1 { Rectangle().strokeBorder(Theme.hairline) }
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
        if part.kind == nil { return stage == 1 ? Theme.edge : .clear }
        return stage == 1 ? Theme.text : color
    }
}

private struct Legend: View {
    let language: AppLanguage

    private var items: [(String, String)] {
        [
            (language.pick("keyword", "palavra-chave"), "kw"),
            (language.pick("identifier", "identificador"), "id"),
            (language.pick("number", "número"), "num"),
            (language.pick("operator", "operador"), "op"),
            (language.pick("punctuation", "pontuação"), "punct"),
        ]
    }

    var body: some View {
        FlowLayout(spacing: 14) {
            ForEach(items, id: \.1) { label, kind in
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
            .foregroundStyle(selected ? Theme.onLink : Theme.secondary)
            .frame(width: 24, height: 24)
            .background(selected ? Theme.link : configuration.isPressed ? Theme.fillHover : Theme.fill, in: Circle())
            .overlay(Circle().strokeBorder(selected ? Theme.link : Theme.edge))
            .contentShape(Circle())
    }
}
