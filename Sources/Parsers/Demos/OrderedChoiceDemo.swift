import ParsersCore
import SwiftUI

/// "A ordem das alternativas muda a linguagem": a mesma regra PEG nas duas ordens, aplicada a
/// `instanceof` ou a `in`.
struct OrderedChoiceDemo: View {
    @Environment(AppModel.self) private var app
    @State private var rule = 0
    @State private var input = OrderedChoice.inputs[0]

    var body: some View {
        let run = OrderedChoice.run(OrderedChoice.rules[rule], on: input)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 22) {
                HStack(spacing: 8) {
                    LabelText(app.l("rule", "regra"))
                    Picker(app.l("Rule", "Regra"), selection: $rule) {
                        ForEach(OrderedChoice.rules.indices, id: \.self) { i in
                            Text(OrderedChoice.label(OrderedChoice.rules[i])).tag(i)
                        }
                    }
                }
                HStack(spacing: 8) {
                    LabelText(app.l("input", "entrada"))
                    Picker(app.l("Input", "Entrada"), selection: $input) {
                        ForEach(OrderedChoice.inputs, id: \.self) { Text($0).tag($0) }
                    }
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()

            VStack(alignment: .leading, spacing: 3) {
                ForEach(run.attempts, id: \.self) { attempt in
                    AttemptRow(attempt: attempt)
                }
                verdict(leftover: run.leftover)
                    .padding(.top, 6)
            }
            .font(.system(size: 13, design: .monospaced))
            .frame(minHeight: 70, alignment: .topLeading)
            .animation(.easeOut(duration: 0.15), value: run)
        }
    }

    private func verdict(leftover: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text("→")
                .fontWeight(.bold)
                .foregroundStyle(leftover.isEmpty ? Theme.pass : Theme.fail)
                .frame(width: 22, alignment: .leading)
            Group {
                if leftover.isEmpty {
                    Text(app.l("The entire input was consumed.", "A entrada inteira foi consumida."))
                } else if app.language == .en {
                    Text("\(Text(leftover).foregroundStyle(TokenPalette.number)) was left unmatched. The parser will fail later, far from the cause.")
                } else {
                    Text("Sobrou \(Text(leftover).foregroundStyle(TokenPalette.number)) sem casar. O parser vai falhar mais adiante, longe da causa.")
                }
            }
            .fontWeight(.semibold)
            .foregroundStyle(Theme.text)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct AttemptRow: View {
    @Environment(AppModel.self) private var app
    let attempt: OrderedChoice.Attempt

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Group {
                switch attempt.outcome {
                case .matched: Text("✓").fontWeight(.bold).foregroundStyle(Theme.pass)
                case .failed: Text("✗").fontWeight(.bold).foregroundStyle(Theme.fail)
                case .skipped: Text("–").foregroundStyle(Theme.tertiary)
                }
            }
            .frame(width: 22, alignment: .leading)
            Text(attempt.message(for: app.language))
                .foregroundStyle(attempt.outcome == .skipped ? Theme.tertiary : Theme.prose)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
