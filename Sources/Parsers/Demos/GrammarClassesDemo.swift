import ParsersCore
import SwiftUI

/// O mapa das classes de gramática: regiões aninhadas, de LR(0) até todas as livres de
/// contexto, com a faixa de LL(1) atravessando. Escolher uma classe, nos botões ou clicando
/// na região, mostra o que a define e uma gramática que só cabe a partir dali.
struct GrammarClassesDemo: View {
    @Environment(AppModel.self) private var app
    let demo: GuideDemo
    @State private var selected = "lr1"
    @State private var hovered: String?
    @Environment(\.appearanceName) private var appearance

    private struct GrammarClass {
        let id: String
        let titleEn: String
        let titlePt: String
        let textEn: String
        let textPt: String
        let grammar: String
        /// A região no SVG do mapa (viewBox 680 × 420).
        let frame: CGRect
        let radius: CGFloat

        func title(for language: AppLanguage) -> String { language.pick(titleEn, titlePt) }
        func text(for language: AppLanguage) -> String { language.pick(textEn, textPt) }
    }

    private static let mapSize = CGSize(width: 680, height: 420)

    // Da região de fora para a de dentro, e a faixa de LL(1) por último, como no SVG.
    private static let classes = [
        GrammarClass(
            id: "cfg",
            titleEn: "All context-free",
            titlePt: "Livres de contexto: todas",
            textEn: "Any set of productions A → α. This includes ambiguous grammars, like the example. Only generalized algorithms accept the entire class.",
            textPt: "Qualquer conjunto de produções A → α. Aqui cabem inclusive as gramáticas ambíguas, como a do exemplo. Só os algoritmos generalizados aceitam a classe inteira.",
            grammar: "E → E \"+\" E | E \"*\" E | num",
            frame: CGRect(x: 8, y: 8, width: 664, height: 404), radius: 10
        ),
        GrammarClass(
            id: "unamb",
            titleEn: "Unambiguous",
            titlePt: "Não ambíguas",
            textEn: "Every string has a single tree, yet you cannot always decide by looking at a fixed number of tokens. Palindromes are the classic case: you only know where the middle is after reading the whole input.",
            textPt: "Cada texto tem uma única árvore, mas nem sempre dá para decidir olhando um número fixo de tokens. Palíndromos são o caso clássico: só se descobre onde fica o meio depois de ler tudo.",
            grammar: "S → \"a\" S \"a\" | \"b\" S \"b\" | ε",
            frame: CGRect(x: 28, y: 46, width: 600, height: 340), radius: 10
        ),
        GrammarClass(
            id: "lr1",
            titleEn: "LR(1)",
            titlePt: "LR(1)",
            textEn: "Decides after seeing the entire right-hand side plus 1 token of lookahead. It is the largest deterministic class with a single token. The example is LR(1), but breaks when LALR merges states: A → c and B → c end up competing for the same reduction.",
            textPt: "Decide depois de ver o lado direito inteiro, mais 1 token de lookahead. É a maior classe determinística com um token. O exemplo é LR(1), mas quebra quando o LALR funde estados: A → c e B → c passam a disputar a mesma redução.",
            grammar: "S → \"a\" A \"d\" | \"b\" B \"d\" | \"a\" B \"e\" | \"b\" A \"e\"\nA → \"c\"\nB → \"c\"",
            frame: CGRect(x: 48, y: 84, width: 500, height: 278), radius: 10
        ),
        GrammarClass(
            id: "lalr",
            titleEn: "LALR(1)",
            titlePt: "LALR(1)",
            textEn: "LR(1) with same-core states merged, keeping the table the size of LR(0). This is what yacc and Bison generate. The example, from the Dragon Book, is LALR(1) but not SLR(1).",
            textPt: "LR(1) com os estados de mesmo núcleo fundidos, o que deixa a tabela do tamanho da LR(0). É o que yacc e Bison geram. O exemplo, do livro do dragão, é LALR(1) mas não SLR(1).",
            grammar: "S → L \"=\" R | R\nL → \"*\" R | id\nR → L",
            frame: CGRect(x: 68, y: 122, width: 350, height: 224), radius: 10
        ),
        GrammarClass(
            id: "slr",
            titleEn: "SLR(1)",
            titlePt: "SLR(1)",
            textEn: "Reduces by A → α whenever the next token is in FOLLOW(A). This guide’s expression grammar is SLR(1) but not LR(0): in the state containing E → T • you need to look at the next token to see whether a * follows.",
            textPt: "Reduz por A → α sempre que o próximo token está em FOLLOW(A). A gramática de expressões deste guia é SLR(1), mas não LR(0): no estado que contém E → T • é preciso olhar o próximo token para saber se vem um *.",
            grammar: "E → E \"+\" T | T\nT → T \"*\" F | F\nF → \"(\" E \")\" | num",
            frame: CGRect(x: 88, y: 160, width: 240, height: 170), radius: 10
        ),
        GrammarClass(
            id: "lr0",
            titleEn: "LR(0)",
            titlePt: "LR(0)",
            textEn: "Reduces without consulting the next token: the state alone must be enough. Few practical grammars fit here.",
            textPt: "Reduz sem consultar o próximo token: o estado, sozinho, precisa bastar. Poucas gramáticas úteis cabem aqui.",
            grammar: "S → \"(\" S \")\" | \"x\"",
            frame: CGRect(x: 108, y: 198, width: 130, height: 116), radius: 10
        ),
        GrammarClass(
            id: "ll1",
            titleEn: "LL(1)",
            titlePt: "LL(1)",
            textEn: "Chooses the production before seeing the right-hand side, looking 1 token ahead. Does not allow left recursion. The example is LL(1) but not LALR(1): when merging states, LALR creates a conflict between reducing by C → E and by D → E.",
            textPt: "Escolhe a produção antes de ver o lado direito, olhando 1 token. Não aceita recursão à esquerda. O exemplo é LL(1) mas não LALR(1): ao fundir estados, o LALR cria um conflito entre reduzir por C → E e por D → E.",
            grammar: "S → \"a\" A | \"b\" B\nA → C \"a\" | D \"b\"\nB → C \"b\" | D \"a\"\nC → E\nD → E\nE → ε",
            frame: CGRect(x: 150, y: 240, width: 372, height: 46), radius: 23
        ),
    ]

    var body: some View {
        let current = Self.classes.first { $0.id == selected } ?? Self.classes[2]
        VStack(alignment: .leading, spacing: 14) {
            map
            FlowLayout(spacing: 6) {
                ForEach(Self.classes, id: \.id) { cls in
                    Button(cls.title(for: app.language)) { selected = cls.id }
                        .buttonStyle(ChipStyle(selected: cls.id == selected))
                        .accessibilityAddTraits(cls.id == selected ? .isSelected : [])
                }
            }
            // As colunas 5 : 6 do original, fixas para o texto não pular de largura entre classes.
            SplitLayout(split: 5 / 11) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(current.title(for: app.language))
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .foregroundStyle(Theme.text)
                    Text(current.text(for: app.language))
                        .font(.system(size: 13.5))
                        .lineSpacing(3)
                        .foregroundStyle(Theme.prose)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.trailing, 24)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                CodeBlock(snippet: CodeSnippet(guideGrammar: current.grammar), size: 12)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .frame(minHeight: 150, alignment: .top)
            .padding(.top, 14)
            .overlay(alignment: .top) {
                Rectangle()
                    .stroke(Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .frame(height: 1)
            }
        }
    }

    @ViewBuilder private var map: some View {
        if let svg = demo.svg, let image = SVGCache.image(svg, appearance: appearance) {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .overlay {
                    GeometryReader { geo in
                        let scale = geo.size.width / Self.mapSize.width
                        ZStack(alignment: .topLeading) {
                            if let hovered, hovered != selected, let cls = Self.classes.first(where: { $0.id == hovered }) {
                                outline(cls, scale: scale, width: 2.2)
                            }
                            if let cls = Self.classes.first(where: { $0.id == selected }) {
                                outline(cls, scale: scale, width: 3)
                            }
                            Color.clear
                                .contentShape(Rectangle())
                                .onTapGesture { location in
                                    if let id = region(at: location, scale: scale) { selected = id }
                                }
                                .onContinuousHover { phase in
                                    if case .active(let location) = phase {
                                        hovered = region(at: location, scale: scale)
                                    } else {
                                        hovered = nil
                                    }
                                }
                        }
                    }
                }
                .frame(maxWidth: Self.mapSize.width)
                .frame(maxWidth: .infinity)
                .accessibilityElement()
                .accessibilityLabel(app.l(
                    "Nested grammar classes: LR(0) inside SLR(1), inside LALR(1), inside LR(1), inside unambiguous grammars, inside all context-free grammars. LL(1) cuts across the smaller LR classes and fits inside LR(1).",
                    "Classes de gramáticas aninhadas: LR(0) dentro de SLR(1), dentro de LALR(1), dentro de LR(1), dentro das não ambíguas, dentro de todas as gramáticas livres de contexto. LL(1) atravessa as classes LR menores e está contida em LR(1)."
                ))
        }
    }

    private func outline(_ cls: GrammarClass, scale: CGFloat, width: CGFloat) -> some View {
        let lane = cls.id == "ll1"
        return RoundedRectangle(cornerRadius: cls.radius * scale, style: .circular)
            .stroke(lane ? TokenPalette.identifier : TokenPalette.nonterminal, lineWidth: width)
            .frame(width: cls.frame.width * scale, height: cls.frame.height * scale)
            .offset(x: cls.frame.minX * scale, y: cls.frame.minY * scale)
            .allowsHitTesting(false)
    }

    /// A região mais de cima no ponto: a faixa de LL(1), depois da menor para a maior.
    private func region(at point: CGPoint, scale: CGFloat) -> String? {
        guard scale > 0 else { return nil }
        let p = CGPoint(x: point.x / scale, y: point.y / scale)
        return Self.classes.reversed().first { $0.frame.contains(p) }?.id
    }
}
