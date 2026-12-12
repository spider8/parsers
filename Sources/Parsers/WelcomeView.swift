import ParsersCore
import SwiftUI

/// A tela de abertura do protótipo: a expressão desfocada ao fundo, três atalhos e os recentes.
struct WelcomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(Navigator.self) private var nav

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Centrado sob o subtítulo: a imagem é mais larga que a janela (os glifos têm
                // tamanho fixo), e um seletor no canto direito dela ficava fora da tela.
                hero.overlay {
                    languageSwitcher.offset(y: 118)
                }
                HStack(alignment: .top, spacing: 12) {
                    readingCard
                    practiceCard
                    ShortcutCard(
                        title: app.l("Build a parser", "Construir um parser"),
                        detail: app.l(
                            "Write an expression and watch the tree grow, token by token.",
                            "Escreva uma expressão e veja a árvore nascer, token por token."
                        ),
                        symbol: "hammer",
                        color: Theme.brand
                    ) { nav.go(.bench) }
                }
                .padding(.top, 20)
                recents
                    .frame(width: 660)
                    .padding(.top, 34)
                    .padding(.bottom, 48)
            }
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .ignoresSafeArea(edges: .top)
    }

    private var languageSwitcher: some View {
        Menu {
            Picker(app.l("Language", "Idioma"), selection: Binding(get: { app.language }, set: { app.setLanguage($0) })) {
                ForEach(AppLanguage.allCases) { Text($0.displayName).tag($0) }
            }
            .pickerStyle(.inline)
        } label: {
            Label(app.language.displayName, systemImage: "globe")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.text)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
        }
        .buttonStyle(.glass)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(app.l("Change language", "Trocar idioma"))
        .accessibilityLabel(app.l("Language", "Idioma"))
    }

    private var hero: some View {
        ZStack {
            Color.adaptive(dark: 0x20232C, light: 0xE6EAF4)
            HStack(spacing: 64) {
                ForEach(Array(Self.glyphs.enumerated()), id: \.offset) { _, glyph in
                    Text(glyph.0).foregroundStyle(glyph.1)
                }
            }
            .font(.system(size: 300, weight: .bold, design: .monospaced))
            .fixedSize()
            .blur(radius: 34)
            .opacity(0.6)
            .offset(y: 10)
        }
        .frame(height: 400)
        .clipped()
        // The image fades into the window background in either appearance.
        .mask(LinearGradient(stops: [.init(color: .black, location: 0.4), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
        .overlay {
            VStack(spacing: 4) {
                Text("Parsers")
                    .font(.system(size: 46, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.text)
                Text(app.l("from text to tree", "do texto à árvore"))
                    .font(.system(size: 18, design: .serif).italic())
                    .foregroundStyle(Theme.secondary)
            }
            .offset(y: 40)
        }
        // Continues mirrored and blurred underneath the glass sidebar.
        .backgroundExtensionEffect()
        .accessibilityElement(children: .combine)
    }

    /// 2 * (x + 4), each symbol in its token category color.
    private static let glyphs: [(String, Color)] = [
        ("2", TokenPalette.number), ("*", TokenPalette.op), ("(", TokenPalette.punctuation),
        ("x", TokenPalette.identifier), ("+", TokenPalette.op), ("4", TokenPalette.nonterminal), (")", TokenPalette.punctuation),
    ]

    private var readingCard: some View {
        let chapters = Catalog.chapters(for: app.language)
        let read = app.progress.state.visitedChapters
        let next = chapters.first { if case .chapter(let id) = $0.route { !read.contains(id) } else { false } }
        let done = chapters.count - chapters.filter { if case .chapter(let id) = $0.route { !read.contains(id) } else { false } }.count
        return ShortcutCard(
            title: done == 0 ? app.l("Start reading", "Começar a ler") : app.l("Continue reading", "Continuar lendo"),
            detail: next.map { app.l("Next: \($0.title).", "Próximo: \($0.title).") }
                ?? app.l("You've gone through every chapter.", "Você passou por todos os capítulos."),
            symbol: "book",
            color: Color(hex: 0xE8903A),
            progress: (done, chapters.count)
        ) { nav.go(next?.route ?? chapters[0].route) }
    }

    private var practiceCard: some View {
        let exercises = app.book.exercises
        let next = exercises.first { !app.progress.progress($0.id).solved }
        let solved = exercises.filter { app.progress.progress($0.id).solved }.count
        return ShortcutCard(
            title: app.l("Practice", "Praticar"),
            detail: next.map { app.l("Next exercise: \($0.title).", "Próximo exercício: \($0.title).") }
                ?? app.l("All exercises solved.", "Todos os exercícios resolvidos."),
            symbol: "chevron.left.forwardslash.chevron.right",
            color: Color(hex: 0xC15AF0),
            progress: (solved, exercises.count)
        ) { nav.go(.exercise((next ?? exercises[0]).id)) }
    }

    private var recents: some View {
        VStack(alignment: .leading, spacing: 4) {
            LabelText(app.l("Recent", "Recentes"))
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1) }
            let visits = app.progress.state.recent.compactMap { v in Route(key: v.route).map { ($0, v.at) } }
            if visits.isEmpty {
                Text(app.l("Items you open will appear here.", "O que você abrir aparece aqui."))
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondary)
                    .padding(10)
            }
            ForEach(visits, id: \.0) { route, date in
                RecentRow(
                    title: app.title(of: route),
                    section: app.section(of: route) ?? "",
                    symbol: symbol(route),
                    when: date
                ) { nav.go(route) }
            }
        }
    }

    private func symbol(_ route: Route) -> String {
        if case .exercise = route { return "chevron.left.forwardslash.chevron.right" }
        return Catalog.item(for: route, language: app.language)?.item.symbol ?? "doc"
    }
}

private struct ShortcutCard: View {
    @Environment(AppModel.self) private var app
    let title: String
    let detail: String
    let symbol: String
    let color: Color
    var progress: (done: Int, total: Int)?
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top) {
                    Image(systemName: symbol)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(color, in: RoundedRectangle(cornerRadius: 9))
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 18, height: 18)
                        .background(Theme.fillHover, in: Circle())
                }
                .padding(.bottom, 16)
                Text(title).font(.system(size: 13.5, weight: .bold)).foregroundStyle(Theme.text)
                Text(detail)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.secondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if let progress {
                    HStack(spacing: 8) {
                        ProgressView(value: Double(progress.done), total: Double(max(progress.total, 1)))
                            .tint(color)
                            .controlSize(.small)
                        Text(app.l("\(progress.done) of \(progress.total)", "\(progress.done) de \(progress.total)"))
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(Theme.secondary)
                            .monospacedDigit()
                    }
                    .padding(.top, 8)
                }
            }
            .padding(16)
            .frame(width: 212, height: 172, alignment: .topLeading)
            .card(fill: hovering ? Theme.fillHover : Theme.fill)
            .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(title)
        .accessibilityHint(detail)
    }
}

private struct RecentRow: View {
    @Environment(AppModel.self) private var app
    let title: String
    let section: String
    let symbol: String
    let when: Date
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondary)
                    .frame(width: 18)
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .frame(width: 210, alignment: .leading)
                    .lineLimit(1)
                Text(section)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
                Spacer()
                Text(when.formatted(.relative(presentation: .named).locale(app.language.locale)))
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondary)
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(hovering ? Theme.fill : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

struct WelcomeInspector: View {
    @Environment(AppModel.self) private var app
    @Environment(Navigator.self) private var nav

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                RichTextView(html: app.l(
                    """
                    <p>A parser reads text and returns a tree. This app teaches you how to build one across four connected parts.</p>
                    <p><b>Fundamentals</b> and <b>Techniques</b> form the guide: what a parser does, grammars, and the families of parsing algorithms—each chapter with interactive diagrams.</p>
                    <p>The <b>exercises</b> ask you to write your own parser in TypeScript for increasingly rich formats, from a timestamp to a mini-language. Tests run as you type.</p>
                    <p>In <b>Build your parser</b>, the grammar and bench bring it all together: edit <code>calc.gram</code> and compare recursive descent, Pratt, and LR(1) on the same expression.</p>
                    """,
                    """
                    <p>Um parser lê texto e devolve uma árvore. Este app ensina a construir um, em quatro partes que se alimentam.</p>
                    <p><b>Fundamentos</b> e <b>Técnicas</b> são o guia: o que um parser faz, gramáticas e as famílias de algoritmos, cada capítulo com diagramas para mexer.</p>
                    <p>Os <b>exercícios</b> pedem um parser seu, em TypeScript, para formatos cada vez maiores: de um horário até uma mini-linguagem. Os testes rodam enquanto você digita.</p>
                    <p>Em <b>Construa seu parser</b>, a gramática e a bancada juntam tudo: edite o <code>calc.gram</code> e compare descida recursiva, Pratt e LR(1) na mesma expressão.</p>
                    """
                ))
                Button(app.l("Start with the first chapter", "Começar pelo primeiro capítulo")) {
                    nav.go(Catalog.chapters(for: app.language)[0].route)
                }
                .buttonStyle(.link)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
    }
}
