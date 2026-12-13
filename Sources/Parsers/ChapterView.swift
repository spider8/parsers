import ParsersCore
import SwiftUI

/// Um capítulo do guia: texto em serifa numa coluna de leitura, com figuras e diagramas
/// interativos no meio, como no original.
struct ChapterView: View {
    @Environment(Navigator.self) private var nav
    @Environment(AppModel.self) private var app
    let chapter: Chapter

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                // Coluna de leitura centrada; figuras, código e diagramas saem dela para os dois lados.
                VStack(spacing: 20) {
                    header.id("top")
                    ForEach(Array(chapter.blocks.enumerated()), id: \.offset) { _, block in
                        ChapterBlockView(block: block)
                            .id(anchor(of: block))
                    }
                    NextChapterButton(current: chapter.id)
                        .frame(maxWidth: Theme.measure, alignment: .leading)
                        .padding(.top, 24)
                }
                .frame(maxWidth: Theme.pageWidth)
                .padding(.horizontal, 44)
                .padding(.top, 34)
                .padding(.bottom, 60)
                .frame(maxWidth: .infinity)
            }
            .scrollEdgeEffectStyle(.hard, for: .top)
            .onChange(of: nav.anchor, initial: true) { _, anchor in
                guard let anchor else { return }
                withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo(anchor, anchor: .top) }
                nav.anchor = nil
            }
        }
        .environment(\.openURL, OpenURLAction { url in
            if url.scheme == "parsers", url.host == "chapter" {
                nav.go(.chapter(url.lastPathComponent))
                return .handled
            }
            return .systemAction
        })
        .onAppear { app.progress.markVisited(chapter.id) }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(chapter.eyebrow, color: Catalog.item(for: .chapter(chapter.id), language: app.language)?.section.color ?? Theme.link)
            Text(chapter.title)
                .font(Theme.pageTitle)
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: Theme.measure, alignment: .leading)
        .padding(.bottom, 8)
    }

    private func anchor(of block: ChapterBlock) -> String? {
        switch block {
        case .heading(_, _, let anchor): anchor
        case .demo(let demo): demo.id
        default: nil
        }
    }
}

struct ChapterBlockView: View {
    let block: ChapterBlock

    var body: some View {
        content.frame(maxWidth: isWide ? .infinity : Theme.measure, alignment: .leading)
    }

    /// Blocos que saem da coluna de leitura, como as figuras no app de referência.
    private var isWide: Bool {
        switch block {
        case .code, .facts, .prosCons, .table, .columns, .grammarPair, .figure, .demo: true
        case .prose, .heading, .uses, .glossary, .refs: false
        }
    }

    @ViewBuilder private var content: some View {
        switch block {
        case .prose(let html, let note):
            RichTextView(html: html, size: note ? 13 : Theme.bodySize, color: note ? Theme.secondary : Theme.prose)
        case .heading(let level, let text, _):
            if level <= 3 {
                Text(text)
                    .font(Theme.sectionTitle)
                    .foregroundStyle(Theme.text)
                    .padding(.top, 18)
            } else {
                LabelText(text, color: Theme.text).padding(.top, 8)
            }
        case .uses(let label, let html):
            HStack(alignment: .top, spacing: 14) {
                Rectangle().fill(Theme.tertiary).frame(width: 2)
                VStack(alignment: .leading, spacing: 6) {
                    LabelText(label)
                    RichTextView(html: html, size: 14, color: Theme.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        case .code(let snippet):
            CodeBlock(snippet: snippet, size: 12.5)
        case .facts(let items):
            FactsGrid(items: items)
        case .glossary(let items):
            GlossaryList(items: items)
        case .prosCons(let pc):
            ProsConsView(value: pc)
        case .table(let table):
            GuideTableView(table: table)
        case .columns(let columns):
            ColumnsView(columns: columns)
        case .grammarPair(let pair):
            GrammarPairView(pair: pair)
        case .refs(let refs):
            ReferencesView(refs: refs)
        case .figure(let figure):
            FigureCard(title: figure.title, caption: figure.caption) {
                SVGFigure(svg: figure.svg, label: figure.label)
            }
        case .demo(let demo):
            DemoView(demo: demo)
        }
    }
}

// MARK: - Peças

/// Moldura comum a figuras e diagramas: título em cima, legenda embaixo.
struct FigureCard<Content: View>: View {
    let title: String?
    let caption: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                Divider().overlay(Theme.hairline)
            }
            content
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let caption {
                Divider().overlay(Theme.hairline)
                RichTextView(html: caption, size: 12, color: Theme.secondary, design: .default)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
            }
        }
        .card()
    }
}

/// As figuras estáticas do guia. O SVG traz nomes no lugar das cores; aqui eles viram as cores
/// do tema na aparência atual, e o NSImage desenha.
struct SVGFigure: View {
    @Environment(\.appearanceName) private var appearance
    let svg: String
    var label: String?

    var body: some View {
        if let image = SVGCache.image(svg, appearance: appearance) {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: image.size.width)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(label ?? "")
        }
    }

}

extension EnvironmentValues {
    /// A aparência do AppKit que corresponde ao esquema de cores e ao contraste desta view.
    var appearanceName: NSAppearance.Name {
        switch (colorScheme, colorSchemeContrast) {
        case (.dark, .increased): .accessibilityHighContrastDarkAqua
        case (.dark, _): .darkAqua
        case (_, .increased): .accessibilityHighContrastAqua
        default: .aqua
        }
    }
}

@MainActor
enum SVGCache {
    private struct Key: Hashable {
        let svg: String
        let appearance: NSAppearance.Name
    }

    private static var images: [Key: NSImage] = [:]

    static func image(_ svg: String, appearance: NSAppearance.Name) -> NSImage? {
        let key = Key(svg: svg, appearance: appearance)
        if let hit = images[key] { return hit }
        let colors = palette(appearance)
        let image = NSImage(data: Data(FigureColor.resolve(svg) { colors[$0] ?? "#808080" }.utf8))
        images[key] = image
        return image
    }

    /// Cada cor das figuras sai do tema, resolvida na aparência pedida.
    private static func palette(_ name: NSAppearance.Name) -> [FigureColor: String] {
        var colors: [FigureColor: NSColor] = [:]
        NSAppearance(named: name)?.performAsCurrentDrawingAppearance {
            let base: [FigureColor: Color] = [
                .surface: Theme.node, .ink: Theme.text, .ink2: Theme.figureLine, .muted: Theme.secondary,
                .rule: Theme.edge, .ruleStrong: Theme.edge, .accent: Theme.link, .accentInk: Theme.onLink,
                .err: Theme.fail, .nt: TokenPalette.nonterminal,
            ]
            colors = base.compactMapValues { NSColor($0).usingColorSpace(.sRGB) }
        }
        if let surface = colors[.surface] {
            colors[.accentFill] = colors[.accent]?.blended(withFraction: 0.87, of: surface)
            colors[.errFill] = colors[.err]?.blended(withFraction: 0.91, of: surface)
            colors[.ntEdge] = colors[.nt]?.blended(withFraction: 0.4, of: surface)
        }
        return colors.mapValues { c in
            String(format: "#%02X%02X%02X", Int((c.redComponent * 255).rounded()), Int((c.greenComponent * 255).rounded()), Int((c.blueComponent * 255).rounded()))
        }
    }
}

private struct FactsGrid: View {
    let items: [Definition]

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                VStack(alignment: .leading, spacing: 6) {
                    // Duas linhas: na janela mínima a coluna fica estreita para
                    // "How it’s built" e "Como se obtém".
                    LabelText(item.term, lines: 2)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(RichText.plain(item.html))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                if i < items.count - 1 { Divider().overlay(Theme.hairline) }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .card()
    }
}

private struct GlossaryList: View {
    let items: [Definition]

    var body: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 24, verticalSpacing: 14) {
            ForEach(items, id: \.self) { item in
                GridRow {
                    Text(item.term)
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .foregroundStyle(TokenPalette.nonterminal)
                        .frame(width: 170, alignment: .leading)
                    RichTextView(html: item.html, size: 15)
                }
                Divider().overlay(Theme.hairline).gridCellColumns(2)
            }
        }
        .frame(maxWidth: Theme.measure + 120, alignment: .leading)
    }
}

private struct ProsConsView: View {
    @Environment(AppModel.self) private var app
    let value: ProsCons

    var body: some View {
        HStack(alignment: .top, spacing: 28) {
            side(app.l("Pros", "Vantagens"), items: value.pros, color: Theme.pass, symbol: "plus")
            side(app.l("Cons", "Desvantagens"), items: value.cons, color: Theme.fail, symbol: "minus")
        }
        .padding(.vertical, 6)
    }

    private func side(_ title: String, items: [String], color: Color, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LabelText(title, color: color)
            Divider().overlay(Theme.hairline)
            ForEach(items, id: \.self) { html in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: symbol)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(color)
                    RichTextView(html: html, size: 14)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

struct GuideTableView: View {
    let table: GuideTable
    /// Linhas em destaque (pelas chaves); as demais ficam apagadas. Vazio destaca todas.
    var highlighted: Set<String> = []

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Grid(alignment: .topLeading, horizontalSpacing: 18, verticalSpacing: 10) {
                GridRow {
                    ForEach(Array(table.head.enumerated()), id: \.offset) { _, html in
                        Text(RichText.plain(html).uppercased())
                            .font(Theme.label(9.5))
                            .tracking(0.8)
                            .foregroundStyle(Theme.secondary)
                            .frame(minWidth: 90, alignment: .leading)
                    }
                }
                Divider().overlay(Theme.hairline)
                ForEach(Array(table.rows.enumerated()), id: \.offset) { _, row in
                    GridRow {
                        ForEach(Array(row.cells.enumerated()), id: \.offset) { _, cell in
                            TableCell(cell: cell)
                        }
                    }
                    .opacity(dimmed(row) ? 0.3 : 1)
                    Divider().overlay(Theme.hairline)
                }
            }
            // A rolagem lateral mede a altura pelo tamanho ideal da grade; sem isto a grade se
            // redistribui nos 760 pt, as células quebram em outro lugar e a tabela sai cortada
            // em cima e embaixo.
            .fixedSize()
            .padding(16)
            .frame(minWidth: 760, alignment: .leading)
        }
        .card()
        .animation(.easeOut(duration: 0.2), value: highlighted)
    }

    private func dimmed(_ row: GuideTable.Row) -> Bool {
        guard !highlighted.isEmpty, let key = row.key else { return false }
        return !highlighted.contains(key)
    }
}

private struct TableCell: View {
    let cell: GuideTable.Cell

    var body: some View {
        CappedWidth(max: 220) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if let tone = cell.tone {
                    Circle().fill(color(tone)).frame(width: 6, height: 6).offset(y: -1)
                }
                if cell.header {
                    Text(RichText.plain(cell.html))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.text)
                } else {
                    RichTextView(html: cell.html, size: 13)
                }
            }
        }
    }

    private func color(_ tone: GuideTable.Cell.Tone) -> Color {
        switch tone {
        case .good: Theme.pass
        case .fair: Theme.warn
        case .bad: Theme.fail
        }
    }
}

/// Como `.frame(maxWidth:)`, mas propõe a largura máxima também quando a proposta é livre. A
/// grade mede as células pelo tamanho ideal; com `.frame(maxWidth:)` o texto era medido numa
/// linha só e desenhado em três, por cima da linha de baixo.
private struct CappedWidth: Layout {
    let max: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = min(proposal.width ?? max, max)
        return subviews.first?.sizeThatFits(ProposedViewSize(width: width, height: nil)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: nil))
    }
}

private struct ColumnsView: View {
    let columns: [GuideColumn]

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(columns.enumerated()), id: \.offset) { i, col in
                VStack(alignment: .leading, spacing: 8) {
                    Text(col.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.text)
                    RichTextView(html: col.html, size: 13.5, color: Theme.secondary)
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(col.links, id: \.self) { link in
                            if let url = URL(string: link[1]) {
                                Link(link[0], destination: url)
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(Theme.link)
                            }
                        }
                    }
                    .padding(.top, 4)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                if i < columns.count - 1 { Divider().overlay(Theme.hairline) }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .top) { Divider().overlay(Theme.hairline) }
        .overlay(alignment: .bottom) { Divider().overlay(Theme.hairline) }
    }
}

private struct GrammarPairView: View {
    let pair: GrammarPair

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            side(pair.before)
            Text(pair.arrow)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .frame(width: 90)
            side(pair.after)
        }
    }

    private func side(_ side: GrammarPair.Side) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(side.caption)
            CodeBlock(snippet: side.code, size: 12.5)
        }
    }
}

private struct ReferencesView: View {
    let refs: [GuideReference]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(refs, id: \.self) { ref in
                VStack(alignment: .leading, spacing: 2) {
                    if let url = URL(string: ref.url) {
                        Link(destination: url) {
                            HStack(spacing: 4) {
                                Text(ref.title)
                                Image(systemName: "arrow.up.right").font(.system(size: 9, weight: .semibold))
                            }
                        }
                        .font(.system(size: 15, weight: .medium, design: .serif))
                        .foregroundStyle(Theme.link)
                    }
                    Text(ref.note)
                        .font(.system(size: 13, design: .serif))
                        .foregroundStyle(Theme.secondary)
                }
            }
        }
        .frame(maxWidth: Theme.measure, alignment: .leading)
    }
}

private struct NextChapterButton: View {
    @Environment(Navigator.self) private var nav
    @Environment(AppModel.self) private var app
    let current: String

    var body: some View {
        let chapters = Catalog.chapters(for: app.language)
        if let i = chapters.firstIndex(where: { $0.route == .chapter(current) }), i + 1 < chapters.count {
            let next = chapters[i + 1]
            Button { nav.go(next.route) } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        LabelText(app.l("Next", "Próximo"))
                        Text(next.title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.text)
                    }
                    Spacer()
                    Image(systemName: "arrow.right").foregroundStyle(Theme.secondary)
                }
                .padding(14)
                .frame(maxWidth: 360)
                .contentShape(Rectangle())
                .card()
            }
            .buttonStyle(.plain)
        }
    }
}

/// O painel da direita num capítulo: o roteiro da página e onde praticar.
struct ChapterInspector: View {
    @Environment(Navigator.self) private var nav
    @Environment(AppModel.self) private var app
    let chapter: Chapter

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                PageOutline(title: chapter.title, entries: chapter.headings.map { ($0.text, $0.anchor) }) { nav.anchor = $0 }

                let demos = chapter.blocks.compactMap { if case .demo(let d) = $0 { d } else { nil } }
                if !demos.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        LabelText(app.l("Interactive", "Para mexer"))
                        ForEach(demos, id: \.id) { demo in
                            Button { nav.anchor = demo.id } label: {
                                Label(DemoView.name(of: demo, language: app.language), systemImage: "hand.tap")
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.prose)
                        }
                    }
                }

                let practice = (Catalog.practice[chapter.id] ?? []).compactMap(app.book.exercise(id:))
                if !practice.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        LabelText(app.l("Practice", "Pratique"))
                        ForEach(practice) { ex in
                            Button { nav.go(.exercise(ex.id)) } label: {
                                HStack {
                                    Image(systemName: app.progress.progress(ex.id).solved ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(app.progress.progress(ex.id).solved ? Theme.pass : Theme.tertiary)
                                    Text(ex.title).foregroundStyle(Theme.link)
                                }
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 13))
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
    }
}
