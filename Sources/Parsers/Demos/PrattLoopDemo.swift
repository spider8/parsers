import ParsersCore
import SwiftUI

/// "Siga o laço", do protótipo: o parser de Pratt um evento por vez, com min_bp, a pilha de
/// chamadas, a decisão do laço e a árvore parcial em S-expressão.
struct PrattLoopDemo: View {
    @Environment(AppModel.self) private var app
    @State private var source = "1 + 2 * 3"
    @State private var step = 0

    var body: some View {
        let run = Workbench.run(source, options: .init(technique: .pratt, language: app.language))
        let events = run.events
        let event = events.indices.contains(step) ? events[step] : events.last
        VStack(alignment: .leading, spacing: 14) {
            DemoInput(text: $source, presets: ["1 + 2 * 3", "1 * 2 + 3", "1 - 2 - 3", "2 ^ 3 ^ 2"], label: app.l("Expression to parse", "Expressão a analisar"))

            if let event {
                VStack(alignment: .leading, spacing: 8) {
                    PanelLabel(app.l("Token queue", "Fila de tokens"), note: app.l("the ring marks the token the loop is looking at", "o anel marca o token que o laço está olhando"))
                    FlowLayout(spacing: 6) {
                        ForEach(Array(run.tokens.enumerated()), id: \.offset) { i, token in
                            TokenChip(text: token.text, caption: caption(token), color: color(token), state: state(i, event: event, last: step == events.count - 1))
                        }
                    }
                }

                HStack(spacing: 0) {
                    stat(app.l("Step", "Passo"), "\(step + 1)", detail: app.l("of \(events.count)", "de \(events.count)"))
                    divider
                    stat("min_bp", minPower(event).map(String.init) ?? "—")
                    divider
                    stat(app.l("Next", "Próximo"), next(run, event))
                    divider
                    stat(app.l("Calls on stack", "Chamadas na pilha"), "\(event.stack.count)")
                }
                .padding(.vertical, 4)

                HStack(alignment: .top, spacing: 12) {
                    DemoPanel {
                        PanelLabel(app.l("Decision", "Decisão"))
                        if let decision = event.decision {
                            Text(decision.text(for: app.language))
                                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                                .foregroundStyle(decision.descends ? Theme.pass : Theme.warn)
                        }
                        RichTextView(html: event.message, size: 13, color: event.isError ? Theme.fail : Theme.secondary)
                    }
                    DemoPanel {
                        PanelLabel(app.l("Tree so far", "Árvore até aqui"))
                        Text(run.sExpression(at: event))
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Theme.text)
                            .textSelection(.enabled)
                        if !event.stack.isEmpty {
                            Text(event.stack.joined(separator: " › "))
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(Theme.secondary)
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Button(app.l("Next step", "Próximo passo")) { step = min(step + 1, events.count - 1) }
                        .buttonStyle(.borderedProminent)
                        .disabled(step >= events.count - 1)
                    Button(app.l("Run to end", "Até o fim")) { step = events.count - 1 }
                        .disabled(step >= events.count - 1)
                    Button(app.l("Reset", "Reiniciar")) { step = 0 }
                        .disabled(step == 0)
                }
                .controlSize(.regular)
            }
        }
        .onChange(of: source) { step = 0 }
    }

    private var divider: some View {
        Rectangle().fill(Theme.hairline).frame(width: 1, height: 34).padding(.horizontal, 16)
    }

    private func stat(_ title: String, _ value: String, detail: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            LabelText(title)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(value).font(.system(size: 17, weight: .bold, design: .monospaced)).foregroundStyle(Theme.text)
                if let detail { Text(detail).font(.system(size: 11)).foregroundStyle(Theme.secondary) }
            }
        }
    }

    private func caption(_ token: Workbench.Token) -> String {
        guard token.kind == .op, let bp = Workbench.Options(language: app.language).bindingPower(token.text) else { return token.label(for: app.language) }
        return "\(bp.left)·\(bp.right)"
    }

    private func color(_ token: Workbench.Token) -> Color {
        switch token.kind {
        case .number: TokenPalette.number
        case .op: TokenPalette.op
        case .open, .close: TokenPalette.punctuation
        case .invalid: Theme.fail
        case .end: Theme.secondary
        }
    }

    /// O token olhado é o que acabou de ser consumido, ou o próximo quando o laço só espiou.
    private func state(_ i: Int, event: Workbench.Event, last: Bool) -> TokenChip.State {
        if last { return .normal }
        let looked = event.advancesToken ? event.consumed - 1 : event.consumed
        if i == looked { return .current }
        return i < looked ? .done : .normal
    }

    private func minPower(_ event: Workbench.Event) -> Int? {
        guard let top = event.stack.last, let open = top.firstIndex(of: "("), let close = top.lastIndex(of: ")") else { return nil }
        return Int(top[top.index(after: open)..<close])
    }

    private func next(_ run: Workbench.Run, _ event: Workbench.Event) -> String {
        if let decision = event.decision { return "\(decision.op) → \(decision.leftPower)" }
        guard run.tokens.indices.contains(event.consumed) else { return "—" }
        let token = run.tokens[event.consumed]
        if token.kind == .end { return "$" }
        if let bp = Workbench.Options(language: app.language).bindingPower(token.text), token.kind == .op { return "\(token.text) → \(bp.left)" }
        return token.text
    }
}
