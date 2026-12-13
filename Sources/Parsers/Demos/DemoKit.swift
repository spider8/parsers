import ParsersCore
import SwiftUI

// Peças comuns aos diagramas do guia: fichas de token, árvores, controle de passos e entradas.

/// Cor de cada categoria de nó ou token, como as classes k-* do guia.
enum KindColor {
    static func of(_ kind: String) -> Color {
        switch kind {
        case "num": TokenPalette.number
        case "op": TokenPalette.op
        case "id": TokenPalette.identifier
        case "kw": TokenPalette.keyword
        case "nt": TokenPalette.nonterminal
        case "punct": TokenPalette.punctuation
        case "err", "bad": Theme.fail
        default: Theme.secondary
        }
    }

    static func of(_ token: GuideToken) -> Color {
        switch token.type {
        case .num: TokenPalette.number
        case .op: TokenPalette.op
        case .id: TokenPalette.identifier
        case .lparen, .rparen: TokenPalette.punctuation
        case .bad: Theme.fail
        case .eof: Theme.secondary
        }
    }
}

/// Rótulo de painel: caixa alta, com um comentário opcional mais apagado.
struct PanelLabel: View {
    let title: String
    var note: String?

    init(_ title: String, note: String? = nil) {
        self.title = title
        self.note = note
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            // Numa coluna estreita quem encolhe é a nota, nunca o nome do painel.
            LabelText(title)
                .fixedSize()
            if let note {
                Text(note)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.tertiary)
                    .lineLimit(1)
                    .help(note)
            }
        }
    }
}

struct TokenChip: View {
    enum State { case normal, done, current }

    @Environment(AppModel.self) private var app
    let text: String
    let token: GuideToken?
    let customCaption: String?
    let color: Color
    var state: State = .normal

    init(_ token: GuideToken, caption: String? = nil, state: State = .normal) {
        text = token.display
        self.token = token
        self.customCaption = caption
        color = KindColor.of(token)
        self.state = state
    }

    init(text: String, caption: String, color: Color, state: State = .normal) {
        self.text = text
        self.token = nil
        self.customCaption = caption
        self.color = color
        self.state = state
    }

    private var resolvedCaption: String {
        customCaption ?? token?.kindLabel(for: app.language) ?? ""
    }

    var body: some View {
        VStack(spacing: 1) {
            Text(text)
                .font(.system(size: 14, weight: .semibold, design: .monospaced))
            Text(resolvedCaption)
                .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                .opacity(0.85)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(color.opacity(0.55)))
        .overlay {
            if state == .current {
                RoundedRectangle(cornerRadius: 7).strokeBorder(Theme.link, lineWidth: 2).padding(-3)
            }
        }
        .opacity(state == .done ? 0.38 : 1)
    }
}

/// Os tokens de uma entrada, com os já consumidos apagados e o próximo marcado.
struct TokenStrip: View {
    let tokens: [GuideToken]
    var position: Int?
    var finished = false
    var caption: (Int, GuideToken) -> String? = { _, _ in nil }

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(Array(tokens.enumerated()), id: \.offset) { i, token in
                TokenChip(token, caption: caption(i, token), state: state(i))
            }
        }
        .frame(minHeight: 40, alignment: .topLeading)
        .animation(.easeOut(duration: 0.15), value: position)
    }

    private func state(_ i: Int) -> TokenChip.State {
        guard let position else { return .normal }
        if finished || i < position { return .done }
        return i == position ? .current : .normal
    }
}

/// Dispõe as filhas em linhas, quebrando quando a largura acaba.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for i in row.indices {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    /// A linha de base é a da primeira filha, para alinhar com um rótulo ao lado.
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGFloat? {
        guard guide == .firstTextBaseline, let first = subviews.first else { return nil }
        return bounds.minY + first.dimensions(in: .unspecified)[.firstTextBaseline]
    }

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = [Row()]
        for i in subviews.indices {
            let size = subviews[i].sizeThatFits(.unspecified)
            let extra = rows[rows.count - 1].indices.isEmpty ? size.width : size.width + spacing
            if rows[rows.count - 1].width + extra > width, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            let gap: CGFloat = rows[rows.count - 1].indices.isEmpty ? 0 : spacing
            rows[rows.count - 1].indices.append(i)
            rows[rows.count - 1].width += size.width + gap
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows
    }
}

/// Uma floresta desenhada como no guia: caixas coloridas pelo tipo do nó, ligadas por arestas.
struct TreeView: View {
    @Environment(AppModel.self) private var app
    let roots: [GuideTree]
    var fresh: Set<Int> = []
    var empty: String?
    var minHeight: CGFloat = 60

    var body: some View {
        let layout = TreeLayout(roots: roots)
        let pad: CGFloat = 11
        Group {
            if roots.isEmpty {
                Text(empty ?? app.l("no nodes yet", "nenhum nó ainda"))
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Theme.tertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    ZStack(alignment: .topLeading) {
                        let hidden = Set(layout.nodes.filter { $0.tree.cls == "is-hidden" }.map(\.id))
                        Canvas { ctx, _ in
                            for edge in layout.edges {
                                var path = Path()
                                path.move(to: edge.from)
                                path.addLine(to: edge.to)
                                // Aresta que toca um nó ainda não criado fica tão apagada quanto ele.
                                let faded = hidden.contains(edge.parent) || hidden.contains(edge.child)
                                ctx.stroke(
                                    path,
                                    with: .color(Theme.edge.opacity(faded ? 0.1 : 1)),
                                    style: StrokeStyle(lineWidth: 1.4, dash: edge.dashed ? [4, 3] : [])
                                )
                            }
                        }
                        ForEach(layout.nodes) { node in
                            TreeNodeBox(node: node, fresh: fresh.contains(node.id))
                                .offset(x: node.frame.minX, y: node.frame.minY)
                        }
                    }
                    .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
                    .padding(pad)
                    .frame(maxWidth: .infinity)
                }
                .defaultScrollAnchor(.center)
            }
        }
        .frame(minHeight: minHeight)
        .animation(.easeOut(duration: 0.2), value: roots)
    }
}

private struct TreeNodeBox: View {
    let node: TreeLayout.Node
    let fresh: Bool

    var body: some View {
        let t = node.tree
        let color = KindColor.of(t.kind)
        let ghost = t.cls == "is-ghost" || t.cls == "is-dim"
        VStack(spacing: 2) {
            if let tag = t.tag {
                Text(tag)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
            }
            Text(t.label)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(color)
        }
        .lineLimit(1)
        .fixedSize()
        .frame(width: node.width, height: node.height)
        .background(
            Theme.node.mix(with: color, by: fresh ? 0.28 : ghost ? 0.05 : 0.09),
            in: RoundedRectangle(cornerRadius: 5)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 5)
                .strokeBorder(color, style: StrokeStyle(lineWidth: fresh ? 2.4 : 1.3, dash: ghost ? [4, 3] : []))
        )
        .overlay(alignment: .topLeading) {
            if let badge = t.badge {
                Text("\(badge)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(Theme.node)
                    .frame(width: 18, height: 18)
                    .background(Theme.text, in: Circle())
                    .offset(x: -9, y: -9)
            }
        }
        .opacity(t.cls == "is-hidden" ? 0.1 : t.cls == "is-dim" ? 0.6 : 1)
        .scaleEffect(fresh ? 1.04 : 1)
    }
}

/// Os botões de passo do guia: início, anterior, reproduzir, próximo, régua e contagem, com a
/// mensagem do passo embaixo.
struct StepperBar: View {
    @Environment(AppModel.self) private var app
    @Binding var index: Int
    let count: Int
    let message: String
    var kind: StepKind = .other

    @State private var playing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Button { togglePlay() } label: {
                    Label(
                        playing ? app.l("Pause", "Pausar") : app.l("Play", "Reproduzir"),
                        systemImage: playing ? "pause.fill" : "play.fill"
                    )
                        .frame(minWidth: 82)
                }
                .buttonStyle(.borderedProminent)
                ControlGroup {
                    Button { go(0) } label: { Image(systemName: "backward.end.fill") }
                        .help(app.l("Back to start", "Voltar ao início"))
                        .accessibilityLabel(app.l("Back to start", "Voltar ao início"))
                        .disabled(index == 0)
                    Button { go(index - 1) } label: { Image(systemName: "backward.frame.fill") }
                        .help(app.l("Previous step", "Passo anterior"))
                        .accessibilityLabel(app.l("Previous step", "Passo anterior"))
                        .disabled(index == 0)
                    Button { go(index + 1) } label: { Image(systemName: "forward.frame.fill") }
                        .help(app.l("Next step", "Próximo passo"))
                        .accessibilityLabel(app.l("Next step", "Próximo passo"))
                        .disabled(index >= count - 1)
                }
                .fixedSize()
                Slider(
                    value: Binding(get: { Double(index) }, set: { playing = false; index = Int($0.rounded()) }),
                    in: 0...Double(max(1, count - 1)),
                    step: 1
                )
                .disabled(count < 2)
                Text("\(min(index + 1, count)) / \(count)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
                    .frame(minWidth: 52, alignment: .trailing)
            }
            .controlSize(.small)

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(kind == .error ? "✗" : kind == .accept ? "✓" : "▸")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(kind == .error ? Theme.fail : kind == .accept ? Theme.pass : Theme.link)
                RichTextView(html: message, size: 14)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .inset()
        }
        .task(id: playing) {
            guard playing else { return }
            if index >= count - 1 { index = 0 }
            while playing, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(1150))
                guard playing, !Task.isCancelled else { break }
                if index >= count - 1 { playing = false } else { index += 1 }
            }
        }
        .onChange(of: count) { playing = false }
    }

    private func go(_ i: Int) {
        playing = false
        index = max(0, min(count - 1, i))
    }

    private func togglePlay() {
        playing.toggle()
    }
}

/// Campo de entrada dos diagramas, monoespaçado, com exemplos prontos ao lado.
struct DemoInput: View {
    @Environment(AppModel.self) private var app
    @Binding var text: String
    var presets: [String] = []
    var label: String?

    var body: some View {
        let resolvedLabel = label ?? app.l("Input", "Entrada")
        VStack(alignment: .leading, spacing: 8) {
            if !presets.isEmpty {
                // Muitos exemplos quebram linha em vez de alargar o diagrama.
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    LabelText(app.l("input", "entrada"))
                    FlowLayout(spacing: 6) {
                        ForEach(presets, id: \.self) { preset in
                            Button(preset) { text = preset }
                                .buttonStyle(ChipStyle(selected: preset == text))
                        }
                    }
                }
            }
            TextField(resolvedLabel, text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 15, design: .monospaced))
                .foregroundStyle(Theme.text)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .inset()
                .overlay(RoundedRectangle(cornerRadius: Theme.insetRadius).strokeBorder(Theme.hairline))
                .autocorrectionDisabled()
                .accessibilityLabel(resolvedLabel)
        }
    }
}

struct ChipStyle: ButtonStyle {
    var selected = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11.5, design: .monospaced))
            .foregroundStyle(selected ? Theme.text : Theme.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(selected ? AnyShapeStyle(Theme.link.opacity(0.28)) : AnyShapeStyle(Theme.fillHover), in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Capsule())
    }
}

/// A entrada com um ^ embaixo de onde o parser parou, e a mensagem.
struct ErrorCaret: View {
    let source: String
    let error: GuideParseError

    var body: some View {
        let at = error.at ?? source.count
        let caret = Text("\n" + String(repeating: " ", count: at) + "^ " + RichText.plain(error.message))
            .foregroundStyle(Theme.fail)
        Text("\(Text(source.isEmpty ? " " : source).foregroundStyle(Theme.text))\(caret)")
    }
}

extension ErrorCaret {
    func styled() -> some View {
        self
            .font(.system(size: 13, design: .monospaced))
            .textSelection(.enabled)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .tinted(Theme.fail)
    }
}

/// Um painel dentro de um diagrama.
struct DemoPanel<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .inset()
    }
}

/// Abaixo de `minWidth` o conteúdo mantém essa largura e rola de lado. Sempre dentro do mesmo
/// ScrollView, para o diagrama não perder o passo em que está quando a janela muda de tamanho.
private struct SidewaysScroll: ViewModifier {
    let minWidth: CGFloat
    @State private var available: CGFloat = 0

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 0)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { available = $0 }
            ScrollView(.horizontal) {
                content.frame(width: max(available, minWidth), alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
    }
}

extension View {
    @ViewBuilder func scrollsSideways(below minWidth: CGFloat) -> some View {
        if minWidth > 0 { modifier(SidewaysScroll(minWidth: minWidth)) } else { self }
    }
}
