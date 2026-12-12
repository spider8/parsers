import ParsersCore
import SwiftUI

/// A Biblioteca do Scanner: a aba Guia do playground original, que traduz gramática em código e
/// explica Scanner, TokenStream e ParseError método a método.
struct LibraryView: View {
    @Environment(AppModel.self) private var app
    @Environment(Navigator.self) private var nav
    @State private var sourceKey: SourceKey?

    /// O trecho do scanner.ts que a folha de código abre.
    struct SourceKey: Identifiable {
        let key: String
        var id: String { key }
    }

    enum Section: String, CaseIterable, Identifiable {
        case ebnf, summary, pick, lab, mistakes, scanner, tokenStream, editor
        var id: String { rawValue }
        func title(for language: AppLanguage) -> String {
            switch self {
            case .ebnf: language.pick("From EBNF to code", "Do EBNF ao código")
            case .summary: language.pick("The methods, at a glance", "Os métodos, em uma tabela")
            case .pick: language.pick("Which one to use?", "Qual usar?")
            case .lab: language.pick("Cursor lab", "Laboratório do cursor")
            case .mistakes: language.pick("Common mistakes", "Erros comuns")
            case .scanner: language.pick("Scanner, method by method", "Scanner, método a método")
            case .tokenStream: language.pick("TokenStream and ParseError", "TokenStream e ParseError")
            case .editor: language.pick("The editor and the ground rules", "O editor e as regras do jogo")
            }
        }
    }

    var body: some View {
        let lib = app.library
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 20) {
                    header.id("top")

                    heading(.ebnf)
                    prose(app.l(
                        "Where <code>A</code> appears, A is a <b>rule</b>: the function <code>A()</code> consumes on its own, so you only peek (<code>check</code>). Where <code>\"x\"</code> appears, it's a <b>terminal</b> you consume yourself: <code>expect</code> if required, <code>match</code> if optional.",
                        "Onde aparece <code>A</code>, A é uma <b>regra</b>: a função <code>A()</code> consome sozinha, então você só olha (<code>check</code>). Onde aparece <code>\"x\"</code>, é um <b>terminal</b> que você mesmo consome: <code>expect</code> se for obrigatório, <code>match</code> se for opcional."
                    ))
                    VStack(spacing: 10) {
                        ForEach(app.book.reference, id: \.name) { ReferenceCard(row: $0) }
                    }
                    prose(app.l(
                        "FIRST of A is the set of symbols that can begin A. When it doesn't collide across alternatives, a single character of lookahead decides everything.",
                        "FIRST de A é o conjunto de símbolos que podem iniciar A. Quando ele não colide entre as alternativas, um caractere de lookahead decide tudo."
                    ), note: true)

                    heading(.summary)
                    prose(app.l(
                        "All parsing comes down to <b>peeking</b> at what's next without moving the cursor, or <b>consuming</b> by advancing the cursor. The methods differ in that and in what they do when a pattern doesn't match.",
                        "Toda a análise se resume a <b>olhar</b> o que vem a seguir sem mexer no cursor, ou <b>consumir</b>, avançando o cursor. Os métodos se diferenciam por isso e pelo que fazem quando não casa."
                    ))
                    LibraryTable(
                        head: [
                            app.l("Method", "Método"),
                            app.l("Moves cursor?", "Mexe no cursor?"),
                            app.l("On mismatch", "Se não casar"),
                        ],
                        rows: [
                            [
                                "<code>peek()</code>, <code>check(p)</code>, <code>eof()</code>",
                                app.l("no, just peeks", "não, só olha"),
                                app.l("<code>''</code>, <code>null</code>, or <code>false</code>", "<code>''</code>, <code>null</code> ou <code>false</code>"),
                            ],
                            [
                                "<code>match(p)</code>",
                                app.l("only if matched", "só se casar"),
                                app.l("returns <code>null</code>, nothing changes", "devolve <code>null</code>, nada muda"),
                            ],
                            [
                                "<code>expect(p)</code>",
                                app.l("yes", "sim"),
                                app.l("throws <code>ParseError</code>", "lança <code>ParseError</code>"),
                            ],
                            [
                                "<code>next()</code>, <code>skipWs()</code>",
                                app.l("yes, without checking", "sim, sem conferir"),
                                app.l("(always consumes)", "(sempre consome)"),
                            ],
                        ]
                    )

                    heading(.pick)
                    prose(app.l(
                        "After peeking, <b>who consumes?</b> If the next step is calling another rule, use <code>check</code>: that rule consumes. If you consume it yourself, use <code>match</code> when optional and <code>expect</code> when required.",
                        "Depois de olhar, <b>quem consome?</b> Se o próximo passo é chamar outra regra, use <code>check</code>: ela consome. Se é você que consome, use <code>match</code> quando for opcional e <code>expect</code> quando for obrigatório."
                    ))
                    PickTable(rows: lib.pick)

                    heading(.lab)
                    prose(app.l(
                        "Run methods on a piece of text and watch what each one returns and whether the cursor moves. Try <code>check</code> twice in a row, then <code>match</code>; then <code>expect</code> with a pattern that doesn't match.",
                        "Aplique os métodos num texto e veja o que cada um devolve e se o cursor anda. Experimente <code>check</code> duas vezes seguidas, depois <code>match</code>; depois <code>expect</code> com um padrão que não casa."
                    ))
                    CursorLabView()

                    heading(.mistakes)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 12, alignment: .top)], alignment: .leading, spacing: 12) {
                        ForEach(lib.mistakes, id: \.title) { MistakeCard(mistake: $0) }
                    }

                    heading(.scanner)
                    VStack(spacing: 12) {
                        ForEach(lib.methods, id: \.key) { method in
                            MethodCard(method: method) { sourceKey = SourceKey(key: method.key) }
                        }
                    }

                    heading(.tokenStream)
                    prose(app.l(
                        "The same idea, with tokens <code>{ type, value, start, end }</code> instead of characters, and the same rule for choosing between <code>check</code>, <code>match</code>, and <code>expect</code>. <code>ts.pos</code> is the index of the next token.",
                        "A mesma ideia, com tokens <code>{ type, value, start, end }</code> no lugar de caracteres, e a mesma regra para escolher entre <code>check</code>, <code>match</code> e <code>expect</code>. <code>ts.pos</code> é o índice do próximo token."
                    ))
                    LibraryTable(
                        head: ["Scanner", "TokenStream", app.l("Difference", "Diferença")],
                        rows: lib.tokenStream.map { row in
                            ["<code>\(escape(row.scanner))</code>" + (row.scannerReturns.isEmpty ? "" : "<br>" + row.scannerReturns), "<code>\(escape(row.tokenStream))</code>", row.difference]
                        }
                    )
                    CodeBlock(code: app.l(
                        """
                        let t;
                        while ((t = ts.match('op', '+') || ts.match('op', '-'))) {
                          // t.value is '+' or '-'
                        }
                        if (ts.check('kw', 'if')) return ifStmt();   // ifStmt() consumes 'if'
                        const name = ts.expect('ident').value;
                        """,
                        """
                        let t;
                        while ((t = ts.match('op', '+') || ts.match('op', '-'))) {
                          // t.value é '+' ou '-'
                        }
                        if (ts.check('kw', 'if')) return se();   // se() consome o 'if'
                        const nome = ts.expect('ident').value;
                        """
                    ), language: .typeScript)
                    Text("ParseError")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .frame(maxWidth: Theme.measure, alignment: .leading)
                    prose(app.l(
                        "This is the only error that counts as “rejecting the input”; any other error (TypeError, RangeError) shows up as a bug in the parser. Usually you don't construct it by hand: <code>expect</code>, <code>expectEnd</code>, and <code>error</code> already throw it at the right position. Throw <code>new ParseError(msg, pos)</code> directly only outside a cursor, such as in the mini-language interpreter.",
                        "É o único erro que conta como “rejeitar a entrada”; qualquer outro (TypeError, RangeError) aparece como bug do parser. Normalmente você não o cria à mão: <code>expect</code>, <code>expectEnd</code> e <code>error</code> já lançam com a posição certa. Crie direto com <code>throw new ParseError(msg, pos)</code> só fora de um cursor, como no interpretador da mini-linguagem."
                    ))
                    HStack(spacing: 14) {
                        Button(app.l("TokenStream source", "Código do TokenStream")) { sourceKey = SourceKey(key: "TokenStream") }
                        Button(app.l("ParseError source", "Código do ParseError")) { sourceKey = SourceKey(key: "ParseError") }
                    }
                    .buttonStyle(.link)
                    .frame(maxWidth: Theme.measure, alignment: .leading)

                    heading(.editor)
                    EditorNotes()
                }
                .frame(maxWidth: Theme.pageWidth)
                .padding(.horizontal, 44)
                .padding(.top, 30)
                .padding(.bottom, 60)
                .frame(maxWidth: .infinity)
            }
            .onChange(of: nav.anchor, initial: true) { _, anchor in
                guard let anchor else { return }
                withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo(anchor, anchor: .top) }
                nav.anchor = nil
            }
        }
        .sheet(item: $sourceKey) { item in
            LibrarySourceSheet(source: app.librarySource, selection: item.key)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(app.l("Reference", "Referência"), color: Catalog.item(for: .library, language: app.language)?.section.color ?? Theme.link)
            Text(app.l("Scanner library", "Biblioteca do Scanner"))
                .font(Theme.pageTitle)
                .foregroundStyle(Theme.text)
            prose(app.l(
                "Shared across every exercise: how grammar constructs translate to code, plus the methods of <code>Scanner</code>, <code>TokenStream</code>, and <code>ParseError</code>.",
                "A mesma em todos os exercícios: a tradução da gramática para código e os métodos de <code>Scanner</code>, <code>TokenStream</code> e <code>ParseError</code>."
            ))
            Button(app.l("View library source code", "Ver o código-fonte da biblioteca")) { sourceKey = SourceKey(key: "Scanner") }
                .buttonStyle(.link)
        }
        .frame(maxWidth: Theme.measure, alignment: .leading)
        .padding(.bottom, 8)
    }

    private func heading(_ section: Section) -> some View {
        Text(section.title(for: app.language))
            .font(Theme.sectionTitle)
            .foregroundStyle(Theme.text)
            .frame(maxWidth: Theme.measure, alignment: .leading)
            .padding(.top, 18)
            .id(section.rawValue)
    }

    private func prose(_ html: String, note: Bool = false) -> some View {
        RichTextView(html: html, size: note ? 13 : Theme.bodySize, color: note ? Theme.secondary : Theme.prose)
            .frame(maxWidth: Theme.measure, alignment: .leading)
    }
}

private func escape(_ s: String) -> String {
    s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
}

private struct ReferenceCard: View {
    let row: ReferenceRow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text(row.name).font(.system(size: 13, weight: .semibold))
                Text(row.ebnf)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(TokenPalette.keyword)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            Divider()
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 16) { diagram; code }
                VStack(alignment: .leading, spacing: 10) { diagram; code }
            }
            .padding(14)
        }
        .card()
    }

    @ViewBuilder private var diagram: some View {
        // A tabela só tem EBNF válido; a mensagem de erro, em qualquer idioma, nunca aparece.
        if let rule = try? EBNF.parse("x = \(row.ebnf) ;", language: .en).first {
            RailroadView(diagram: Railroad.diagram(for: rule.expr, maxWidth: 340))
                .frame(minWidth: 220, alignment: .leading)
        }
    }

    private var code: some View {
        VStack(alignment: .leading, spacing: 6) {
            CodeBlock(code: row.code, language: .typeScript)
            Text(row.note).font(.system(size: 12)).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Tabela simples com células em HTML curto (código, negrito, quebras de linha).
private struct LibraryTable: View {
    let head: [String]
    let rows: [[String]]

    var body: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                ForEach(head, id: \.self) { title in
                    LabelText(title).padding(10).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .background(Theme.fill)
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                Divider()
                GridRow {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                        RichTextView(html: cell, size: 13, color: Theme.prose)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .clipShape(.rect(cornerRadius: Theme.cardRadius))
        .card()
    }
}

private struct PickTable: View {
    let rows: [ScannerLibrary.Pick]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                if i > 0 { Divider() }
                HStack(alignment: .top, spacing: 14) {
                    Text(row.grammar)
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundStyle(TokenPalette.keyword)
                        .frame(width: 110, alignment: .leading)
                    RichTextView(html: row.situation, size: 13, color: Theme.prose)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    CodeBlock(code: row.code, language: .typeScript)
                        .frame(width: 290, alignment: .leading)
                }
                .padding(10)
            }
        }
        .card()
    }
}

private struct MistakeCard: View {
    let mistake: ScannerLibrary.Mistake

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            RichTextView(html: "<b>\(mistake.title)</b>", size: 13.5, color: Theme.text)
            CodeBlock(code: mistake.code, language: .typeScript)
            RichTextView(html: mistake.why, size: 13, color: Theme.prose)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "wrench.adjustable").foregroundStyle(Theme.pass)
                RichTextView(html: mistake.fix, size: 13, color: Theme.pass)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

/// A etiqueta de cada método: olha, consome, lança ou cria.
private struct KindTag: View {
    let kind: String

    var body: some View {
        Text(kind)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(color.opacity(0.14), in: Capsule())
    }

    private var color: Color {
        switch kind {
        case "olha", "peeks": TokenPalette.identifier
        case "lança", "throws": Theme.fail
        case "cria", "creates": TokenPalette.keyword
        default: Theme.pass
        }
    }
}

private struct MethodCard: View {
    @Environment(AppModel.self) private var app
    let method: ScannerLibrary.Method
    let showSource: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text(method.signature)
                    .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .textSelection(.enabled)
                KindTag(kind: method.kind)
                Spacer()
                Button(app.l("view code", "ver código"), action: showSource).buttonStyle(.link).font(.system(size: 12))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            Divider()
            Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 10) {
                row(app.l("What it does", "O que faz"), html: method.what)
                row(app.l("Returns", "Devolve"), html: method.returns)
                row(app.l("Use when", "Use quando"), html: method.use)
                GridRow {
                    LabelText(app.l("Example", "Exemplo")).frame(width: 96, alignment: .leading)
                    CodeBlock(code: method.example, language: .typeScript)
                }
                row(app.l("Watch out", "Cuidado"), html: method.care)
            }
            .padding(14)
        }
        .card()
    }

    private func row(_ title: String, html: String) -> some View {
        GridRow {
            LabelText(title).frame(width: 96, alignment: .leading)
            RichTextView(html: html, size: 13, color: Theme.prose)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct CursorLabView: View {
    @Environment(AppModel.self) private var app
    @State private var lab = CursorLab(language: AppLanguage.current)
    @State private var pattern = "-"

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                LabelText(app.l("Text", "Texto")).frame(width: 68, alignment: .leading)
                TextField(app.l("Text", "Texto"), text: $lab.source)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 13, design: .monospaced))
                    .autocorrectionDisabled()
            }
            tape
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    LabelText(app.l("Pattern", "Padrão"))
                    Text(app.l("text or /RegExp/", "texto ou /RegExp/")).font(.system(size: 10)).foregroundStyle(Theme.tertiary)
                }
                .frame(width: 68, alignment: .leading)
                TextField(app.l("Pattern", "Padrão"), text: $pattern)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 13, design: .monospaced))
                    .autocorrectionDisabled()
            }
            FlowLayout(spacing: 6) {
                ForEach(CursorLab.Operation.allCases, id: \.self) { op in
                    Button(op.rawValue) {
                        lab.language = app.language
                        lab.run(op, pattern: pattern)
                    }
                        .font(.system(size: 12, design: .monospaced))
                }
                Button { lab.reset() } label: { Label(app.l("Reset", "Recomeçar"), systemImage: "arrow.counterclockwise") }
            }
            .controlSize(.small)
            log
        }
        .padding(16)
        .card()
        .onChange(of: app.language, initial: true) { _, lang in
            lab.language = lang
        }
    }

    private var tape: some View {
        let chars = Array(lab.source)
        return HStack(alignment: .bottom, spacing: 3) {
            ForEach(0...chars.count, id: \.self) { i in
                let c = i < chars.count ? String(chars[i]) : ""
                let mark = lab.highlight.flatMap { $0.range.contains(i) ? $0.kind : nil }
                VStack(spacing: 2) {
                    Text(c.isEmpty ? "∎" : c == " " ? "·" : c)
                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                        .foregroundStyle(i < lab.pos ? Theme.tertiary : Theme.text)
                        .frame(width: 24, height: 28)
                        .background(fill(mark), in: RoundedRectangle(cornerRadius: 5))
                        .overlay {
                            RoundedRectangle(cornerRadius: 5)
                                .strokeBorder(i == lab.pos ? Theme.link : Theme.hairline, lineWidth: i == lab.pos ? 2 : 1)
                        }
                    Text("\(i)").font(.system(size: 9, design: .monospaced)).foregroundStyle(Theme.tertiary)
                }
            }
            Text("pos = \(lab.pos)")
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.link)
                .padding(.leading, 10)
                .padding(.bottom, 16)
        }
        .animation(.easeOut(duration: 0.15), value: lab.pos)
    }

    private func fill(_ mark: CursorLab.Highlight?) -> Color {
        switch mark {
        case .look: TokenPalette.identifier.opacity(0.22)
        case .eat: Theme.pass.opacity(0.22)
        case nil: Theme.inlineCode
        }
    }

    private var log: some View {
        VStack(alignment: .leading, spacing: 5) {
            if lab.log.isEmpty {
                Text(app.l("Results appear here.", "Os resultados aparecem aqui.")).font(.system(size: 12)).foregroundStyle(Theme.tertiary)
            }
            ForEach(lab.log) { entry in
                HStack(spacing: 8) {
                    Text(entry.call).foregroundStyle(Theme.text)
                    Text("→").foregroundStyle(Theme.tertiary)
                    Text(entry.result).foregroundStyle(entry.isError ? Theme.fail : TokenPalette.string)
                    Spacer(minLength: 8)
                    Text(entry.to != entry.from
                        ? "pos \(entry.from) → \(entry.to)"
                        : app.l("pos stays \(entry.from)", "pos continua \(entry.from)"))
                        .foregroundStyle(entry.to != entry.from ? Theme.warn : Theme.tertiary)
                }
                .font(.system(size: 12, design: .monospaced))
                .lineLimit(1)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .topLeading)
        .inset()
    }
}

private struct EditorNotes: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 14) {
            note(
                "TypeScript",
                app.l(
                    "The type after the parentheses says what each function returns: <code>function number(): number</code> returns a numeric value, <code>function integer(): void</code> returns nothing and only consumes. Types are optional and stripped before running.",
                    "O tipo depois dos parênteses diz o que cada função devolve: <code>function numero(): number</code> devolve o valor numérico, <code>function inteiro(): void</code> não devolve nada, só consome. Os tipos são opcionais e são apagados antes de rodar."
                )
            )
            note(
                app.l("Uninitialized variables", "Variáveis sem valor"),
                app.l(
                    "Annotate their type so it's clear what they hold: <code>let s: Scanner;</code> or <code>let ts: TokenStream;</code>.",
                    "Anote o tipo para deixar claro o que são: <code>let s: Scanner;</code> ou <code>let ts: TokenStream;</code>."
                )
            )
            note(
                app.l("Ground rules", "Regras do jogo"),
                app.l(
                    "Declare <code>function parse(src)</code>. Each test runs in a fresh scope. Functions declared at the start of a line (<code>function name() {}</code>) appear in the call tree and are watched for left recursion. Limits: 2.5 s per test, 2,500 recursion levels, and 500k calls. <code>console.log</code> goes to the Console tab.",
                    "Declare <code>function parse(src)</code>. Cada teste roda num escopo novo. Funções declaradas no início da linha (<code>function nome() {}</code>) aparecem na árvore de chamadas e são vigiadas contra recursão à esquerda. Limites: 2,5 s por teste, 2.500 níveis de recursão e 500 mil chamadas. <code>console.log</code> vai para a aba Console."
                )
            )
            note(
                app.l("Call tree", "Árvore de chamadas"),
                app.l(
                    "In the Try it tab, each bar is a function call drawn over the slice of input it consumed. Step through to watch the call stack, with the matching line highlighted in the editor.",
                    "Na aba Experimentar, cada barra é uma chamada de função, desenhada sobre o trecho da entrada que ela consumiu. Avance passo a passo para acompanhar a pilha, com a linha correspondente destacada no editor."
                )
            )
            note(
                app.l("Shortcuts", "Atalhos"),
                app.l(
                    "<kbd>⌘</kbd> + <kbd>↩</kbd> runs the tests. <kbd>⌘</kbd> + <kbd>[</kbd> and <kbd>]</kbd> navigate back and forward between screens.",
                    "<kbd>⌘</kbd> + <kbd>↩</kbd> roda os testes. <kbd>⌘</kbd> + <kbd>[</kbd> e <kbd>]</kbd> voltam e avançam entre telas."
                )
            )
        }
    }

    private func note(_ title: String, _ html: String) -> some View {
        GridRow {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.text)
                .frame(width: 150, alignment: .leading)
            RichTextView(html: html, size: 14, color: Theme.prose)
                .frame(maxWidth: 560, alignment: .leading)
        }
    }
}

/// scanner.ts with an index by class and method; opens on the chosen slice.
private struct LibrarySourceSheet: View {
    @Environment(AppModel.self) private var app
    let source: LibrarySource
    @State var selection: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let groupNames = ["Scanner", "TokenStream", "ParseError", app.l("Types", "Tipos"), app.l("Helpers", "Auxiliares")]
        let groups = groupNames.compactMap { name in
            let items = source.items.filter { $0.group == name }
            return items.isEmpty ? nil : (name, items)
        }
        VStack(spacing: 0) {
            HStack {
                Text(app.l("Library source code", "Código-fonte da biblioteca")).font(.headline)
                Spacer()
                Button(app.l("Copy all", "Copiar tudo")) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(source.text, forType: .string)
                }
                Button(app.l("Close", "Fechar")) { dismiss() }.keyboardShortcut(.cancelAction)
            }
            .padding(14)
            Divider()
            HStack(spacing: 0) {
                List(selection: Binding(get: { selection }, set: { if let s = $0 { selection = s } })) {
                    ForEach(groups, id: \.0) { name, items in
                        Section(name) {
                            ForEach(items) { item in
                                Text(item.isHeader ? "class \(item.label)" : item.label)
                                    .font(.system(size: 12, design: .monospaced))
                                    .tag(item.key)
                            }
                        }
                    }
                }
                .listStyle(.sidebar)
                .frame(width: 210)
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        if let item = source.item(selection) {
                            Text(app.l(
                                "lines \(item.lines.lowerBound)–\(item.lines.upperBound) of scanner.ts",
                                "linhas \(item.lines.lowerBound)–\(item.lines.upperBound) de scanner.ts"
                            ))
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.secondary)
                        }
                        CodeBlock(code: source.excerpt(selection) ?? source.text, language: .typeScript)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(width: 860, height: 580)
    }
}

struct LibraryInspector: View {
    @Environment(AppModel.self) private var app
    @Environment(Navigator.self) private var nav

    var body: some View {
        ScrollView {
            PageOutline(
                title: app.l("Scanner library", "Biblioteca do Scanner"),
                entries: LibraryView.Section.allCases.map { ($0.title(for: app.language), $0.rawValue) }
            ) { nav.anchor = $0 }
                .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
    }
}
