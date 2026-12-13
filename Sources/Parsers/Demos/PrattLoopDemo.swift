import ParsersCore
import SwiftUI

/// "Siga o laço": a implementação completa do capítulo um passo por vez. A pilha mostra cada
/// chamada viva de parseExpr com o seu minBp, o left que já montou e o que está esperando; ao
/// lado, a comparação lbp ≥ minBp que decide se o laço continua.
struct PrattLoopDemo: View {
    @Environment(AppModel.self) private var app
    @State private var source = "1 + 2 * 3 - 4"
    @State private var step = 0

    private static let presets = ["1 + 2 * 3 - 4", "-2 ^ 2", "(1 + 2) * 3", "a = b = c", "f(x, y)", "a ? b : c", "x!"]

    var body: some View {
        let run = PrattTrace.run(source, language: app.language)
        let current = run.steps[min(step, run.steps.count - 1)]
        let finished = current.kind == .done || current.kind == .error
        VStack(alignment: .leading, spacing: 14) {
            DemoInput(text: $source, presets: Self.presets, label: app.l("Expression to parse", "Expressão a analisar"))

            VStack(alignment: .leading, spacing: 8) {
                PanelLabel(app.l("Tokens", "Tokens"), note: app.l("below each one read: what the parser did with it", "embaixo de cada um já lido: o que o parser fez com ele"))
                FlowLayout(spacing: 6) {
                    ForEach(Array(run.tokens.enumerated()), id: \.offset) { i, token in
                        TokenChip(
                            text: token.kind == .end ? "$" : token.text,
                            caption: caption(i, token, run: run, consumed: current.consumed),
                            color: color(token),
                            state: finished ? .normal : i < current.consumed ? .done : i == current.consumed ? .current : .normal
                        )
                    }
                }
            }

            StepperBar(index: $step, count: run.steps.count, message: current.message, kind: stepKind(current.kind))

            HStack(alignment: .top, spacing: 12) {
                DemoPanel {
                    PanelLabel(app.l("Live calls", "Chamadas vivas"), note: app.l("the last one is running", "a última é a que está rodando"))
                    if current.frames.isEmpty {
                        Text(current.kind == .error ? app.l("the parse stopped", "a análise parou") : app.l("every call has returned", "todas as chamadas voltaram"))
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.secondary)
                    }
                    ForEach(Array(current.frames.enumerated()), id: \.offset) { depth, frame in
                        FrameCard(frame: frame, running: depth == current.frames.count - 1)
                            .padding(.leading, CGFloat(depth) * 14)
                    }
                }
                .frame(maxWidth: .infinity)

                DemoPanel {
                    PanelLabel(app.l("The loop decides", "O laço decide"))
                    decision(current)
                    PanelLabel(app.l("Tree so far", "Árvore até aqui"))
                    Text(current.tree)
                        .font(.system(size: 14, weight: .semibold, design: .monospaced))
                        .foregroundStyle(current.kind == .error ? Theme.fail : Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
                .frame(width: 250)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .onChange(of: source) { step = 0 }
    }

    @ViewBuilder
    private func decision(_ step: PrattTrace.Step) -> some View {
        if let comparison = step.comparison {
            Text(comparison.text(for: app.language))
                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                .foregroundStyle(comparison.continues ? Theme.pass : Theme.warn)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Text(idle(step.kind))
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func idle(_ kind: PrattTrace.Step.Kind) -> String {
        switch kind {
        case .call: app.l("A new call starts with a nud, without comparing anything.", "Uma chamada nova começa pelo nud, sem comparar nada.")
        case .nud: app.l("The nud runs before the loop: no comparison yet.", "O nud roda antes do laço: ainda sem comparação.")
        case .led: app.l("The led is done; the loop looks at the next token.", "O led terminou; o laço olha o próximo token.")
        case .close: app.l("A closing token that some nud or led expected.", "Um token de fechamento que algum nud ou led esperava.")
        case .done: app.l("Nothing left to compare.", "Nada mais a comparar.")
        case .error: app.l("The parse stopped with an error.", "A análise parou com erro.")
        case .compare: ""
        }
    }

    private func stepKind(_ kind: PrattTrace.Step.Kind) -> StepKind {
        switch kind {
        case .done: .accept
        case .error: .error
        default: .other
        }
    }

    /// Lido, o token mostra o papel que ganhou; ainda não lido, só a categoria.
    private func caption(_ i: Int, _ token: PrattTrace.Token, run: PrattTrace.Run, consumed: Int) -> String {
        if i < consumed, let role = run.roles[i] {
            switch role {
            case .nud:
                if let bp = PrattTrace.prefix[token.text], token.kind == .op { return "nud \(bp)" }
                return "nud"
            case .led:
                if let bp = PrattTrace.infix[token.text], PrattTrace.postfix[token.text] == nil { return "led \(bp.left)·\(bp.right)" }
                return "led \(PrattTrace.leftPower(token.text) ?? 0)"
            case .punctuation:
                if token.kind == .name { return app.l("name", "nome") }
                return token.text == "," ? app.l("separates", "separa") : app.l("closes", "fecha")
            }
        }
        switch token.kind {
        case .number: return "num"
        case .name: return app.l("name", "nome")
        case .op: return "op"
        case .end: return app.l("end", "fim")
        case .invalid: return "?"
        }
    }

    private func color(_ token: PrattTrace.Token) -> Color {
        switch token.kind {
        case .number: TokenPalette.number
        case .name: TokenPalette.identifier
        case .op: ["(", ")", "[", "]", ",", ":", "."].contains(token.text) ? TokenPalette.punctuation : TokenPalette.op
        case .end: Theme.secondary
        case .invalid: Theme.fail
        }
    }
}

/// Uma chamada viva de parseExpr: o minBp, quem chamou, o left e o que ela está fazendo.
private struct FrameCard: View {
    @Environment(AppModel.self) private var app
    let frame: PrattTrace.Frame
    let running: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("parseExpr(\(frame.minBp))")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(running ? Theme.link : Theme.text)
                Text(app.l("called by the \(frame.caller)", "chamada pelo \(frame.caller)"))
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.tertiary)
                    .lineLimit(1)
            }
            Text("left = \(frame.left ?? "—")")
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(Theme.prose)
                .fixedSize(horizontal: false, vertical: true)
            Text(frame.status)
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(running ? Theme.link : Theme.hairline, lineWidth: running ? 1.5 : 1)
        }
    }
}
