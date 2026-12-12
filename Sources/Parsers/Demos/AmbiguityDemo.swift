import ParsersCore
import SwiftUI

/// "Um texto, duas leituras": as duas árvores que a gramática ingênua E → E op E | num aceita,
/// com o valor de cada uma e qual delas a convenção escolhe.
struct AmbiguityDemo: View {
    @Environment(AppModel.self) private var app
    @State private var selected = 0

    private struct Example {
        let a: Int, o1: String, b: Int, o2: String, c: Int
        /// Qual leitura vale: a que agrupa à esquerda ou a que agrupa à direita.
        let leftWins: Bool
        let noteEn: String
        let notePt: String

        var text: String { "\(a) \(o1) \(b) \(o2) \(c)" }
        func note(for language: AppLanguage) -> String { language.pick(noteEn, notePt) }
    }

    private static let examples = [
        Example(
            a: 8, o1: "-", b: 3, o2: "-", c: 2, leftWins: true,
            noteEn: "Subtraction is left-associative, so the convention is the left tree. The naive grammar accepts both.",
            notePt: "A subtração associa à esquerda, então a convenção é a árvore da esquerda. A gramática ingênua aceita as duas."
        ),
        Example(
            a: 2, o1: "+", b: 3, o2: "*", c: 4, leftWins: false,
            noteEn: "Multiplication has higher precedence than addition: the right tree wins, placing * deeper.",
            notePt: "A multiplicação tem precedência sobre a soma: vale a árvore da direita, em que o * fica mais fundo."
        ),
        Example(
            a: 2, o1: "^", b: 3, o2: "^", c: 2, leftWins: false,
            noteEn: "Exponentiation is right-associative, as in math and JavaScript’s ** operator: the right tree wins.",
            notePt: "A potência associa à direita, como na matemática e no operador ** do JavaScript: vale a árvore da direita."
        ),
    ]

    var body: some View {
        let example = Self.examples[selected]
        let readings = (try? app.engine.readings(example.a, example.o1, example.b, example.o2, example.c)) ?? []
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                ForEach(Self.examples.indices, id: \.self) { i in
                    Button(Self.examples[i].text) { selected = i }
                        .buttonStyle(ChipStyle(selected: i == selected))
                        .accessibilityAddTraits(i == selected ? .isSelected : [])
                }
            }
            if readings.count == 2 {
                DuoPanels {
                    ReadingView(reading: readings[0], chosen: example.leftWins)
                        .accessibilityLabel(app.l("Left-grouped reading", "Leitura agrupando à esquerda"))
                } trailing: {
                    ReadingView(reading: readings[1], chosen: !example.leftWins)
                        .accessibilityLabel(app.l("Right-grouped reading", "Leitura agrupando à direita"))
                }
            }
            // O original põe esta nota na legenda da figura, que muda com o exemplo.
            Text(example.note(for: app.language))
                .font(.system(size: 13))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct ReadingView: View {
    @Environment(AppModel.self) private var app
    let reading: AmbiguousReading
    let chosen: Bool

    var body: some View {
        VStack(spacing: 10) {
            TreeView(roots: [reading.tree])
            HStack(spacing: 6) {
                let value = Text(reading.value).fontWeight(.bold).foregroundStyle(Theme.text)
                Text("\(Text(reading.text + " = ").foregroundStyle(Theme.prose))\(value)")
                if chosen {
                    Pill(text: app.l("convention", "convenção"), color: Theme.pass)
                } else {
                    Pill(text: app.l("discarded", "descartada"), color: Theme.secondary, border: Theme.edge)
                }
            }
            .font(.system(size: 12.5, design: .monospaced))
            .frame(maxWidth: .infinity)
        }
    }
}

/// Selo em caixa alta com contorno, como `.pill` do guia.
private struct Pill: View {
    let text: String
    let color: Color
    var border: Color?

    var body: some View {
        Text(text)
            .textCase(.uppercase)
            .font(Theme.label())
            .tracking(0.6)
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .overlay(Capsule().strokeBorder(border ?? color))
    }
}
