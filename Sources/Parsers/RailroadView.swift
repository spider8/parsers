import ParsersCore
import SwiftUI

/// Desenha um diagrama de sintaxe.
struct RailroadView: View {
    @Environment(AppModel.self) private var app
    let diagram: RailroadDiagram
    var onRule: ((String) -> Void)?

    var body: some View {
        Canvas { ctx, _ in
            let rail = Theme.secondary.opacity(0.8)
            for stroke in diagram.strokes {
                ctx.stroke(path(stroke), with: .color(rail), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
            }
            for arrow in diagram.arrows {
                var p = Path()
                p.addLines(arrow)
                ctx.stroke(p, with: .color(rail), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
            }
            for box in diagram.boxes {
                let (color, radius): (Color, CGFloat) = switch box.kind {
                case .terminal: (TokenPalette.string, box.rect.height / 2)
                case .nonterminal: (TokenPalette.nonterminal, 4)
                case .special: (TokenPalette.keyword, 7)
                }
                let shape = Path(roundedRect: box.rect, cornerRadius: radius)
                ctx.fill(shape, with: .color(Theme.node))
                ctx.fill(shape, with: .color(color.opacity(0.14)))
                ctx.stroke(shape, with: .color(color.opacity(0.7)), lineWidth: 1.2)
                let text = Text(box.label).font(.system(size: 12, design: .monospaced)).foregroundStyle(color)
                ctx.draw(text, at: CGPoint(x: box.rect.midX, y: box.rect.midY))
            }
        }
        .frame(width: diagram.size.width, height: diagram.size.height)
        .overlay(alignment: .topLeading) {
            if let onRule {
                ForEach(Array(diagram.boxes.enumerated()), id: \.offset) { _, box in
                    if box.kind == .nonterminal {
                        Color.clear
                            .frame(width: box.rect.width, height: box.rect.height)
                            .contentShape(Rectangle())
                            .onTapGesture { onRule(box.label) }
                            .help(app.l("Go to rule \(box.label)", "Ir para a regra \(box.label)"))
                            .offset(x: box.rect.minX, y: box.rect.minY)
                    }
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(app.l("Syntax diagram", "Diagrama de sintaxe"))
    }

    private func path(_ steps: [RailroadStep]) -> Path {
        var p = Path()
        for step in steps {
            switch step {
            case .move(let pt): p.move(to: pt)
            case .line(let pt): p.addLine(to: pt)
            case .turn(let corner, let to): p.addArc(tangent1End: corner, tangent2End: to, radius: 10)
            }
        }
        return p
    }
}

/// A gramática de um exercício, como diagramas ou como texto.
struct GrammarPanel: View {
    @Environment(AppModel.self) private var app
    let grammar: String
    @AppStorage("grammarView") private var mode = "diagram"
    @State private var highlighted: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("", selection: $mode) {
                Text(app.l("Diagrams", "Diagramas")).tag("diagram")
                Text("EBNF").tag("ebnf")
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 200)

            if mode == "ebnf" {
                CodeBlock(code: grammar, language: .ebnf)
            } else {
                diagrams
            }
        }
    }

    @ViewBuilder private var diagrams: some View {
        switch Result(catching: { try EBNF.parse(grammar, language: app.language) }) {
        case .success(let rules):
            ScrollViewReader { proxy in
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(rules, id: \.name) { rule in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rule.name)
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundStyle(highlighted == rule.name ? Theme.text : TokenPalette.keyword)
                            ScrollView(.horizontal, showsIndicators: false) {
                                RailroadView(diagram: Railroad.diagram(for: rule.expr, maxWidth: 300)) { target in
                                    highlighted = target
                                    withAnimation { proxy.scrollTo(target, anchor: .top) }
                                }
                            }
                        }
                        .padding(6)
                        .background(highlighted == rule.name ? Theme.link.opacity(0.1) : .clear, in: RoundedRectangle(cornerRadius: 8))
                        .id(rule.name)
                    }
                }
            }
        case .failure:
            CodeBlock(code: grammar, language: .ebnf)
        }
    }
}
