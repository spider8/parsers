import ParsersCore
import SwiftUI

/// A tela de abertura do protótipo: a expressão desfocada ao fundo, três atalhos e os recentes.
struct WelcomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(Navigator.self) private var nav

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero
                HStack(alignment: .top, spacing: 12) {
                    readingCard
                    practiceCard
                    ShortcutCard(
                        title: "Construir um parser",
                        detail: "Escreva uma expressão e veja a árvore nascer, token por token.",
                        symbol: "hammer",
                        color: Color(hex: 0x4A8CF7)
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
        .background(Self.canvas)
    }

    /// O fundo do protótipo; o degradê do topo termina nele.
    private static let canvas = Color(hex: 0x1E1E1E)

    private var hero: some View {
        ZStack {
            Color(hex: 0x20232C)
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
            LinearGradient(stops: [.init(color: .clear, location: 0.4), .init(color: Self.canvas, location: 1)], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 4) {
                Text("Parsers")
                    .font(.system(size: 46, weight: .bold, design: .serif))
                    .foregroundStyle(.white)
                Text("do texto à árvore")
                    .font(.system(size: 18, design: .serif).italic())
                    .foregroundStyle(Theme.prose)
            }
            .offset(y: 40)
        }
        .frame(height: 400)
        .clipped()
        // Por baixo da barra lateral de vidro, a imagem continua espelhada e desfocada.
        .backgroundExtensionEffect()
        .accessibilityElement(children: .combine)
    }

    /// 2 * (x + 4), cada símbolo na cor do seu tipo de token.
    private static let glyphs: [(String, Color)] = [
        ("2", TokenPalette.number), ("*", TokenPalette.op), ("(", TokenPalette.punctuation),
        ("x", TokenPalette.identifier), ("+", TokenPalette.op), ("4", TokenPalette.nonterminal), (")", TokenPalette.punctuation),
    ]

    private var readingCard: some View {
        let chapters = Catalog.chapters
        let read = app.progress.state.visitedChapters
        let next = chapters.first { if case .chapter(let id) = $0.route { !read.contains(id) } else { false } }
        let done = chapters.count - chapters.filter { if case .chapter(let id) = $0.route { !read.contains(id) } else { false } }.count
        return ShortcutCard(
            title: done == 0 ? "Começar a ler" : "Continuar lendo",
            detail: next.map { "Próximo: \($0.title)." } ?? "Você passou por todos os capítulos.",
            symbol: "book",
            color: Color(hex: 0xF5A04A),
            progress: (done, chapters.count)
        ) { nav.go(next?.route ?? chapters[0].route) }
    }

    private var practiceCard: some View {
        let exercises = app.book.exercises
        let next = exercises.first { !app.progress.progress($0.id).solved }
        let solved = exercises.filter { app.progress.progress($0.id).solved }.count
        return ShortcutCard(
            title: "Praticar",
            detail: next.map { "Próximo exercício: \($0.title)." } ?? "Todos os exercícios resolvidos.",
            symbol: "chevron.left.forwardslash.chevron.right",
            color: Color(hex: 0xC15AF0),
            progress: (solved, exercises.count)
        ) { nav.go(.exercise((next ?? exercises[0]).id)) }
    }

    private var recents: some View {
        VStack(alignment: .leading, spacing: 4) {
            LabelText("Recentes")
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) { Rectangle().fill(Color(hex: 0x2E2E30)).frame(height: 1) }
            let visits = app.progress.state.recent.compactMap { v in Route(key: v.route).map { ($0, v.at) } }
            if visits.isEmpty {
                Text("O que você abrir aparece aqui.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.tertiary)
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
        return Catalog.item(for: route)?.item.symbol ?? "doc"
    }
}

private struct ShortcutCard: View {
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
                        .background(Color(hex: 0x38383A), in: Circle())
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
                        Text("\(progress.done) de \(progress.total)")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(Color(hex: 0xC8C8CC))
                            .monospacedDigit()
                    }
                    .padding(.top, 8)
                }
            }
            .padding(16)
            .frame(width: 212, height: 172, alignment: .topLeading)
            .background(Color(hex: hovering ? 0x303033 : 0x2A2A2C), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color(hex: 0x3A3A3C)))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(title)
        .accessibilityHint(detail)
    }
}

private struct RecentRow: View {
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
                Text(when.formatted(.relative(presentation: .named).locale(Locale(identifier: "pt_BR"))))
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondary)
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(hovering ? Color.white.opacity(0.05) : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

struct WelcomeInspector: View {
    @Environment(Navigator.self) private var nav

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                RichTextView(html: """
                <p>Um parser lê texto e devolve uma árvore. Este app ensina a construir um, em quatro partes que se alimentam.</p>
                <p><b>Fundamentos</b> e <b>Técnicas</b> são o guia: o que um parser faz, gramáticas e as famílias de algoritmos, cada capítulo com diagramas para mexer.</p>
                <p>Os <b>exercícios</b> pedem um parser seu, em TypeScript, para formatos cada vez maiores: de um horário até uma mini-linguagem. Os testes rodam enquanto você digita.</p>
                <p>Em <b>Construa seu parser</b>, a gramática e a bancada juntam tudo: edite o <code>calc.gram</code> e compare descida recursiva, Pratt e LR(1) na mesma expressão.</p>
                """)
                Button("Começar pelo primeiro capítulo") { nav.go(Catalog.chapters[0].route) }
                    .buttonStyle(.link)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
    }
}
