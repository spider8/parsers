import ParsersCore
import SwiftUI

/// Roda `parse` numa entrada livre e mostra as chamadas de cada regra em faixas, sobre a
/// entrada, com um passo a passo.
struct TryItView: View {
    let session: ExerciseSession
    @Binding var focusLine: Int?
    @State private var step = 0
    @State private var selected: Int?
    @State private var showEmpty = false
    @State private var playing = false

    var body: some View {
        VStack(spacing: 0) {
            inputBar
            Divider().overlay(Theme.hairline)
            if let trace = session.trace {
                content(trace)
            } else {
                Text("Escreva uma entrada e aperte Enter para ver cada regra que o seu parser chama.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onChange(of: session.trace) { _, trace in
            step = trace.map { CallTree(events: $0.events, names: $0.ruleNames).stepCount } ?? 0
            selected = nil
        }
        .onChange(of: selected) { _, id in
            guard let trace = session.trace, let id else { focusLine = nil; return }
            let tree = CallTree(events: trace.events, names: trace.ruleNames)
            focusLine = tree.nodes.indices.contains(id) && tree.nodes[id].callLine > 0 ? tree.nodes[id].callLine : nil
        }
        .onDisappear { focusLine = nil }
    }

    private var inputBar: some View {
        HStack(spacing: 8) {
            TextField("Entrada", text: Binding(get: { session.tryInput }, set: { session.tryInput = $0 }))
                .font(.system(size: 13, design: .monospaced))
                .textFieldStyle(.roundedBorder)
                .onSubmit { session.runTrace() }
            Button { session.runTrace() } label: { Label("Experimentar", systemImage: "play") }
                .disabled(session.tracing)
            Menu("Exemplos") {
                Button(session.exercise.sample) { session.runTrace(input: session.exercise.sample) }
                Divider()
                ForEach(Array(session.exercise.tests.prefix(14).enumerated()), id: \.offset) { _, t in
                    Button(visibleInput(t.input)) { session.runTrace(input: t.input) }
                }
            }
            .fixedSize()
        }
        .padding(10)
    }

    @ViewBuilder private func content(_ trace: TraceResult) -> some View {
        let tree = CallTree(events: trace.events, names: trace.ruleNames)
        VStack(alignment: .leading, spacing: 0) {
            ResultLine(trace: trace, input: session.traceInput)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            if tree.stepCount > 0 {
                StepControls(step: $step, playing: $playing, count: tree.stepCount, showEmpty: $showEmpty)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 6)
                HSplitView {
                    LaneView(tree: tree, input: session.traceInput, marks: trace.marks, step: step,
                             showEmpty: showEmpty, selected: $selected)
                        .frame(minWidth: 320)
                    CallInfo(tree: tree, step: step, selected: selected)
                        .frame(minWidth: 220, idealWidth: 260, maxWidth: 340)
                }
            } else if trace.compileError == nil {
                Text("Nenhuma regra rastreada. Funções declaradas no topo do código (na coluna 0) aparecem aqui.")
                    .font(.system(size: 12)).foregroundStyle(Theme.secondary).padding(14)
            }
            Spacer(minLength: 0)
        }
        .task(id: playing) {
            guard playing else { return }
            if step >= tree.stepCount { step = 0 }
            while playing, step < tree.stepCount, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(140))
                step += 1
            }
            playing = false
        }
    }
}

private struct ResultLine: View {
    let trace: TraceResult
    let input: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            if let c = trace.compileError {
                Image(systemName: "exclamationmark.octagon.fill").foregroundStyle(Theme.fail)
                Text(c.message + (c.line.map { " (linha \($0))" } ?? "")).font(Theme.mono).foregroundStyle(Theme.fail)
            } else if trace.ok {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.pass)
                Text("parse devolveu").font(.system(size: 12)).foregroundStyle(Theme.secondary)
                ValueText(text: trace.got ?? "undefined").lineLimit(3)
            } else if let e = trace.error {
                Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.fail)
                VStack(alignment: .leading, spacing: 2) {
                    Text(e.kind == "parse" ? "ParseError na posição \(e.pos.map(String.init) ?? "?"): \(e.message)" : e.message)
                        .font(.system(size: 12))
                    if e.kind == "parse", let p = e.pos { CaretInput(input: input, errorPos: p, expectedPos: nil) }
                }
            }
            Spacer()
            if trace.truncated { Text("rastro cortado (muitas chamadas)").font(.system(size: 11)).foregroundStyle(Theme.warn) }
            Text(String(format: "%.2f ms", trace.milliseconds)).font(Theme.mono).foregroundStyle(Theme.tertiary)
        }
        .textSelection(.enabled)
    }
}

private struct StepControls: View {
    @Binding var step: Int
    @Binding var playing: Bool
    let count: Int
    @Binding var showEmpty: Bool

    var body: some View {
        HStack(spacing: 8) {
            Button { step = 0 } label: { Image(systemName: "backward.end.fill") }.help("Início")
            Button { step = max(0, step - 1) } label: { Image(systemName: "chevron.left") }
                .keyboardShortcut(.leftArrow, modifiers: [.command, .option]).help("Passo anterior (⌥⌘←)")
            Button { playing.toggle() } label: { Image(systemName: playing ? "pause.fill" : "play.fill") }
            Button { step = min(count, step + 1) } label: { Image(systemName: "chevron.right") }
                .keyboardShortcut(.rightArrow, modifiers: [.command, .option]).help("Próximo passo (⌥⌘→)")
            Button { step = count } label: { Image(systemName: "forward.end.fill") }.help("Fim")
            Slider(value: Binding(get: { Double(step) }, set: { step = Int($0.rounded()) }), in: 0...Double(max(count, 1)))
            Text("\(step)/\(count)").font(Theme.mono).foregroundStyle(Theme.secondary).frame(width: 70, alignment: .trailing)
            Toggle("Vazias", isOn: $showEmpty).toggleStyle(.checkbox).font(.system(size: 11))
                .help("Mostrar chamadas que não consumiram nada")
        }
        .buttonStyle(.borderless)
        .controlSize(.small)
    }
}

/// A entrada no topo, uma célula por caractere; embaixo, uma caixa por chamada, do tamanho
/// do trecho que ela consumiu.
private struct LaneView: View {
    let tree: CallTree
    let input: String
    let marks: [Int]
    let step: Int
    let showEmpty: Bool
    @Binding var selected: Int?

    private let cell: CGFloat = 19
    private let rowHeight: CGFloat = 24

    var body: some View {
        let chars = Array(input)
        let lanes = tree.lanes(includeEmpty: showEmpty)
        let cursor = tree.cursor(at: step)
        let current = step > 0 && step <= tree.nodeAtStep.count ? tree.nodeAtStep[step - 1] : nil
        let width = CGFloat(max(chars.count, 1) + 1) * cell + 16

        ScrollView([.horizontal, .vertical]) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 0) {
                    ForEach(Array(chars.enumerated()), id: \.offset) { i, ch in
                        Text(ch == " " ? "·" : ch == "\n" ? "↵" : String(ch))
                            .font(.system(size: 14, design: .monospaced))
                            .foregroundStyle(i < cursor ? Theme.text : Theme.tertiary)
                            .frame(width: cell, height: 24)
                            .background(i < cursor ? Theme.link.opacity(0.16) : .clear)
                            .overlay(alignment: .bottom) {
                                if marks.contains(i) { Rectangle().fill(Theme.fail).frame(height: 2) }
                            }
                    }
                    Text("$").font(.system(size: 12, design: .monospaced)).foregroundStyle(Theme.tertiary).frame(width: cell, height: 24)
                }
                ZStack(alignment: .topLeading) {
                    Color.clear.frame(width: width, height: CGFloat(lanes.count) * rowHeight)
                    ForEach(Array(lanes.enumerated()), id: \.offset) { row, ids in
                        ForEach(ids, id: \.self) { id in
                            let n = tree.nodes[id]
                            if n.enterStep < step {
                                let boxWidth = max(cell * 0.9, CGFloat(n.end - n.start) * cell - 2)
                                CallBox(node: n, width: boxWidth, finished: n.exitStep < step, current: current == id, selected: selected == id)
                                    .frame(width: boxWidth, height: rowHeight - 3)
                                    .offset(x: CGFloat(n.start) * cell + 1, y: CGFloat(row) * rowHeight)
                                    .onTapGesture { selected = (selected == id ? nil : id) }
                            }
                        }
                    }
                }
            }
            .padding(14)
        }
        .defaultScrollAnchor(.topLeading)
    }
}

private struct CallBox: View {
    let node: CallNode
    let width: CGFloat
    let finished: Bool
    let current: Bool
    let selected: Bool

    /// O nome cortado para a largura da caixa. Numa regra que consumiu um caractere só cabe a
    /// inicial, e ela diz mais que as reticências que o sistema poria no lugar do nome inteiro.
    private var label: String {
        let fits = max(1, Int((width - 6) / 6.1))
        if node.rule.count <= fits { return node.rule }
        return fits < 4 ? String(node.rule.prefix(fits)) : node.rule.prefix(fits - 1) + "…"
    }

    var body: some View {
        let color = node.threw && finished ? Theme.fail : TokenPalette.nonterminal
        Text(label)
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .foregroundStyle(finished ? color : Theme.text)
            .background(color.opacity(finished ? 0.14 : 0.3), in: RoundedRectangle(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(selected ? Theme.text : current ? color : color.opacity(0.4), lineWidth: selected || current ? 1.5 : 1))
            .help(node.rule + "(" + node.args + ")")
            .contentShape(Rectangle())
    }
}

private struct CallInfo: View {
    let tree: CallTree
    let step: Int
    let selected: Int?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let id = selected, tree.nodes.indices.contains(id) {
                    let n = tree.nodes[id]
                    LabelText("Chamada")
                    Text("\(n.rule)(\(n.args))").font(Theme.mono).foregroundStyle(TokenPalette.nonterminal)
                    info("Trecho", "posições \(n.start) a \(n.end)" + (n.isEmpty ? " (não consumiu nada)" : ""))
                    if n.threw { info("Lançou", n.error ?? "exceção", color: Theme.fail) }
                    else if let r = n.result { info("Devolveu", r) }
                    if n.callLine > 0 { info("Chamada na linha", "\(n.callLine)") }
                } else {
                    LabelText("Pilha de chamadas")
                    let stack = tree.stack(at: step)
                    if stack.isEmpty {
                        Text(step == 0 ? "Nada rodou ainda." : "Pilha vazia: parse terminou.")
                            .font(.system(size: 12)).foregroundStyle(Theme.secondary)
                    }
                    ForEach(stack.reversed(), id: \.self) { id in
                        let n = tree.nodes[id]
                        Text("\(n.rule)(\(n.args))").font(Theme.mono).foregroundStyle(Theme.text).lineLimit(1)
                    }
                    Text("Clique numa caixa para ver a chamada.").font(.system(size: 11)).foregroundStyle(Theme.tertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
        }
        .background(Theme.panel.opacity(0.4))
    }

    private func info(_ title: String, _ value: String, color: Color = Theme.text) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            LabelText(title, color: Theme.tertiary)
            Text(value).font(Theme.mono).foregroundStyle(color).textSelection(.enabled)
        }
    }
}
