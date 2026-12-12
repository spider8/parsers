import ParsersCore
import SwiftUI

/// "Descida recursiva, passo a passo": as três funções, a pilha de chamadas e as árvores que
/// nascem na volta de cada chamada.
struct RecursiveDescentDemo: View {
    @Environment(AppModel.self) private var app
    @State private var source = "1 + 2 * 3"
    @State private var step = 0

    var body: some View {
        let trace = app.engine.recursiveDescent(source)
        let current = trace.steps.indices.contains(step) ? trace.steps[step] : trace.steps.last
        VStack(alignment: .leading, spacing: 14) {
            DemoInput(text: $source, presets: ["1 + 2 * 3", "(1 + 2) * 3", "8 - 3 - 2", "1 + * 2"], label: app.l("Recursive descent parser input", "Entrada do parser de descida recursiva"))
            if let current {
                StepperBar(index: $step, count: trace.steps.count, message: current.msg, kind: current.type)
                HStack(alignment: .top, spacing: 14) {
                    DemoPanel {
                        PanelLabel(app.l("The three functions", "As três funções"))
                        ForEach(["expr", "term", "factor"], id: \.self) { fn in
                            let on = current.stack.last == fn
                            CodeBlock(snippet: CodeSnippet(segments: app.guide.rdCode[fn] ?? []), size: 10.5)
                                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(on ? Theme.link : .clear, lineWidth: 1.5))
                                .opacity(on ? 1 : 0.5)
                        }
                    }
                    .frame(width: 440)

                    DemoPanel {
                        PanelLabel("Tokens", note: app.l("the ring marks the next one", "o anel marca o próximo"))
                        TokenStrip(tokens: trace.tokens, position: current.pos, finished: current.type == .accept)
                        PanelLabel(app.l("Call stack", "Pilha de chamadas"), note: app.l("top at the top", "topo em cima"))
                        CallStackView(frames: current.stack)
                        PanelLabel(app.l("Trees built so far", "Árvores já montadas"))
                        TreeView(
                            roots: current.roots,
                            fresh: Set([current.fresh?.id].compactMap { $0 }),
                            empty: app.l("no nodes yet: the tree only grows as calls return", "nenhum nó ainda: a árvore só nasce na volta das chamadas"),
                            minHeight: 152
                        )
                    }
                }
                .animation(.easeOut(duration: 0.15), value: step)
            }
        }
        .onChange(of: source) { step = 0 }
    }
}

/// Pilha de chamadas vertical: o topo em cima, destacado.
struct CallStackView: View {
    @Environment(AppModel.self) private var app
    let frames: [String]
    var minHeight: CGFloat = 150

    var body: some View {
        VStack(spacing: 4) {
            Spacer(minLength: 0)
            if frames.isEmpty {
                Text(app.l("empty stack", "pilha vazia"))
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
            }
            ForEach(Array(frames.enumerated().reversed()), id: \.offset) { i, frame in
                let top = i == frames.count - 1
                HStack {
                    Text(frame.contains("(") ? frame : frame + "()").fontWeight(.semibold)
                    Spacer()
                    Text(app.l("level \(i + 1)", "nível \(i + 1)")).font(.system(size: 10)).foregroundStyle(Theme.secondary)
                }
                .font(.system(size: 13, design: .monospaced))
                .foregroundStyle(top ? Theme.link : Theme.text)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(top ? Theme.link.opacity(0.1) : Theme.fill, in: RoundedRectangle(cornerRadius: Theme.chipRadius))
                .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius).strokeBorder(top ? Theme.link : Theme.hairline))
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .bottom)
        .padding(.bottom, 5)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.edge).frame(height: 2) }
    }
}
