import ParsersCore
import SwiftUI

/// O painel da direita de um exercício: enunciado, gramática, o que devolver, teoria e dicas.
struct ExerciseInspector: View {
    let session: ExerciseSession

    var body: some View {
        let ex = session.exercise
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                RichTextView(html: ex.summary, size: 16)

                section("Gramática") {
                    GrammarPanel(grammar: ex.grammar)
                }

                section("O que parse devolve") {
                    RichTextView(html: ex.returns, size: 14)
                }

                section("Dicas") {
                    HintsView(session: session)
                }

                section("A ideia") {
                    RichTextView(html: ex.theory, size: 15)
                }

                if let world = ex.world {
                    section("No mundo real") {
                        RichTextView(html: world, size: 14, color: Theme.secondary)
                    }
                }

                if !ex.links.isEmpty {
                    section("Para ler mais") {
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
                .background(Theme.warn.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            }
            HStack {
                if shown < hints.count {
                    Button {
                        session.showNextHint()
                    } label: {
                        Label(shown == 0 ? "Mostrar uma dica" : "Mais uma dica", systemImage: "lightbulb")
                    }
                    Text("\(shown) de \(hints.count)").font(.system(size: 11)).foregroundStyle(Theme.tertiary)
                }
                Spacer()
                if shown > 0 {
                    Button("Esconder") { session.hideHints() }.buttonStyle(.link)
                }
            }
            .controlSize(.small)
        }
    }
}

/// A gramática em EBNF, com realce.
struct GrammarPanel: View {
    let grammar: String

    var body: some View {
        CodeBlock(code: grammar, language: .ebnf)
    }
}
