import ParsersCore
import SwiftUI

/// O painel da direita de um exercício: enunciado, gramática, o que devolver, teoria e dicas.
struct ExerciseInspector: View {
    @Environment(AppModel.self) private var app
    let session: ExerciseSession

    var body: some View {
        let ex = session.exercise
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                RichTextView(html: ex.summary, size: 15)

                section(app.l("Grammar", "Gramática")) {
                    GrammarPanel(grammar: ex.grammar)
                }

                section(app.l("What parse returns", "O que parse devolve")) {
                    RichTextView(html: ex.returns, size: 14)
                }

                section(app.l("Hints", "Dicas")) {
                    HintsView(session: session)
                }

                section(app.l("The idea", "A ideia")) {
                    RichTextView(html: ex.theory, size: 15)
                }

                if let world = ex.world {
                    section(app.l("In the real world", "No mundo real")) {
                        RichTextView(html: world, size: 14, color: Theme.secondary)
                    }
                }

                if !ex.links.isEmpty {
                    section(app.l("Further reading", "Para ler mais")) {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(ex.links, id: \.url) { link in
                                VStack(alignment: .leading, spacing: 2) {
                                    Link(link.title, destination: link.url).font(.system(size: 13, weight: .medium))
                                    Text(link.note).font(.system(size: 12)).foregroundStyle(Theme.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 22)
            .padding(.vertical, 20)
        }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LabelText(title)
            content()
        }
    }
}

private struct HintsView: View {
    @Environment(AppModel.self) private var app
    let session: ExerciseSession

    var body: some View {
        let hints = session.exercise.hints
        let shown = session.hintsShown
        VStack(alignment: .leading, spacing: 10) {
            ForEach(0..<shown, id: \.self) { i in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(i + 1)").font(Theme.label()).foregroundStyle(Theme.warn)
                    RichTextView(html: hints[i], size: 14)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.warn.opacity(0.1), in: .rect(cornerRadius: Theme.insetRadius))
            }
            HStack {
                if shown < hints.count {
                    Button {
                        session.showNextHint()
                    } label: {
                        Label(
                            shown == 0 ? app.l("Show a hint", "Mostrar uma dica") : app.l("Another hint", "Mais uma dica"),
                            systemImage: "lightbulb"
                        )
                    }
                    Text(app.l("\(shown) of \(hints.count)", "\(shown) de \(hints.count)")).font(.system(size: 11)).foregroundStyle(Theme.tertiary)
                }
                Spacer()
                if shown > 0 {
                    Button(app.l("Hide", "Esconder")) { session.hideHints() }.buttonStyle(.link)
                }
            }
            .controlSize(.small)
        }
    }
}
