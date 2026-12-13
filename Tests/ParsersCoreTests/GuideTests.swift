import AppKit
import Foundation
import JavaScriptCore
import Testing
@testable import ParsersCore

private func loadGuide(_ language: AppLanguage) -> Guide {
    try! Guide.load(from: ResourceLocator.directory(for: language))
}

@Test(arguments: AppLanguage.allCases)
func guideHasEveryChapter(_ language: AppLanguage) {
    let guide = loadGuide(language)
    let ids = guide.chapters.map(\.id)
    #expect(ids == [
        "conceito", "gramaticas", "familias", "descida-recursiva", "ll1", "pratt", "lr", "peg",
        "combinadores", "generalizados", "producao", "comparativo", "mundo-real", "glossario", "fontes",
    ])
    for chapter in guide.chapters {
        #expect(!chapter.title.isEmpty, "\(language):\(chapter.id)")
        #expect(!chapter.blocks.isEmpty, "\(language):\(chapter.id)")
    }
}

@Test(arguments: AppLanguage.allCases)
func guideProseUsesOnlyKnownMarkup(_ language: AppLanguage) {
    let guide = loadGuide(language)
    let tag = try! NSRegularExpression(pattern: "</?[a-z]+[ >]")
    for chapter in guide.chapters {
        for case .prose(let html, _) in chapter.blocks {
            let plain = RichText.plain(html)
            #expect(tag.firstMatch(in: plain, range: NSRange(plain.startIndex..., in: plain)) == nil, "\(language):\(chapter.id): \(plain.prefix(80))")
        }
    }
}

@Test(arguments: AppLanguage.allCases)
func guideCodeKeepsItsHighlighting(_ language: AppLanguage) throws {
    let guide = loadGuide(language)
    let rd = try #require(guide.chapter(id: "descida-recursiva"))
    let code = try #require(rd.blocks.compactMap { if case .code(let c) = $0 { c } else { nil } }.first)
    #expect(code.text.hasPrefix(language.pick("// Parser state", "// O estado do parser")))
    #expect(code.spans.first?.kind == .comment)
    #expect(code.spans.contains { $0.kind == .keyword })
    #expect(Set(guide.rdCode.keys) == ["expr", "term", "factor"])
}

@Test(arguments: AppLanguage.allCases)
func guideChapterFactsAndHeadings(_ language: AppLanguage) throws {
    let guide = loadGuide(language)
    let pratt = try #require(guide.chapter(id: "pratt"))
    #expect(pratt.facts.map(\.term).contains(language.pick("Direction", "Direção")))
    let conceito = try #require(guide.chapter(id: "conceito"))
    #expect(conceito.headings.map(\.text).contains(language.pick("CST and AST", "CST e AST")))
}

@Test(arguments: AppLanguage.allCases)
func guideLinksBetweenChaptersStayInsideTheApp(_ language: AppLanguage) throws {
    let guide = loadGuide(language)
    let familias = try #require(guide.chapter(id: "familias"))
    let links = familias.blocks.flatMap { block -> [String] in
        if case .columns(let cols) = block { return cols.flatMap { $0.links.map { $0[1] } } }
        return []
    }
    #expect(!links.isEmpty)
    #expect(links.allSatisfy { $0.hasPrefix("parsers://chapter/") })
}

@Test(arguments: AppLanguage.allCases)
func guideFiguresRenderAsImages(_ language: AppLanguage) {
    let guide = loadGuide(language)
    var count = 0
    for chapter in guide.chapters {
        for block in chapter.blocks {
            let svg: String? = switch block {
            case .figure(let f): f.svg
            case .demo(let d): d.svg
            default: nil
            }
            guard let svg else { continue }
            count += 1
            #expect(!svg.contains("marker-end"), "\(language):\(chapter.id)")
            #expect(!svg.contains("class="), "\(language):\(chapter.id)")
            #expect(!svg.contains("#"), "\(language):\(chapter.id)")
            let resolved = FigureColor.resolve(svg) { _ in "#808080" }
            #expect(!resolved.contains("{"), "\(language):\(chapter.id)")
            let image = NSImage(data: Data(resolved.utf8))
            #expect(image != nil && image!.size.width > 100, "\(language):\(chapter.id)")
        }
    }
    #expect(count == 6)
}

@Test(arguments: AppLanguage.allCases)
func guidePickChipsCarryTheTableTheyFilter(_ language: AppLanguage) throws {
    let guide = loadGuide(language)
    let comparativo = try #require(guide.chapter(id: "comparativo"))
    let demo = try #require(comparativo.blocks.compactMap { if case .demo(let d) = $0, d.id == "pick-chips" { d } else { nil } }.first)
    let table = try #require(demo.table)
    #expect(table.id == "cmp")
    #expect(table.rows.compactMap(\.key) == ["rd", "ll", "pratt", "lr", "peg", "comb", "earley", "glr"])
    #expect(demo.options?.map { $0[0] } == ["lang", "dsl", "expr", "spec", "editor", "amb"])
    #expect(!comparativo.blocks.contains { if case .table = $0 { true } else { false } })
}

/// O código que vem logo depois de um título do capítulo de Pratt.
private func prattCode(_ language: AppLanguage, after anchor: String) throws -> String {
    let blocks = try #require(loadGuide(language).chapter(id: "pratt")).blocks
    let start = try #require(blocks.firstIndex { if case .heading(_, _, anchor) = $0 { true } else { false } }, "\(anchor)")
    let code = blocks[start...].lazy.compactMap { if case .code(let snippet) = $0 { snippet.text } else { nil } }.first
    return try #require(code, "\(anchor)")
}

/// Roda um script no JavaScriptCore com `code` e `inputs` como globais e devolve o array que ele
/// produz.
private func runGuideJS(code: String, inputs: [String], _ script: String) throws -> [String] {
    let context = try #require(JSContext())
    var failure: String?
    context.exceptionHandler = { _, error in failure = error?.toString() }
    context.setObject(code, forKeyedSubscript: "code" as NSString)
    context.setObject(inputs, forKeyedSubscript: "inputs" as NSString)
    let value = context.evaluateScript(script)
    #expect(failure == nil, "\(failure ?? "")")
    return value?.toArray() as? [String] ?? []
}

/// O capítulo diz que as sete formas passam pelos mesmos testes: aqui elas passam de fato.
@Test(arguments: AppLanguage.allCases)
func prattSevenFormsAgree(_ language: AppLanguage) throws {
    let forms: [(anchor: String, entry: String)] = [
        ("a-escada-de-niveis-sem-nud-sem-led-sem-tabela", "expr()"),
        ("b-precedence-climbing-uma-tabela-so-para-binarios", "climb(1)"),
        ("c-pratt-com-pares-ao-estilo-do-matklad-nud-e-led-implicitos", "exprBp(0)"),
        ("d-nud-e-led-em-tabelas-o-laco-nao-conhece-operador-nenhum", "parseExpr(0)"),
        ("e-crockford-cada-token-e-um-objeto-com-nud-e-led", "expression(0)"),
        ("f-a-tabela-de-regras-do-clox-um-nivel-por-operador", "parsePrecedence(P.TERM)"),
        ("g-shunting-yard-sem-recursao", "shuntingYard()"),
    ]
    let cases: KeyValuePairs = [
        "-2 ^ 2": "(- (^ 2 2))", "2 ^ 3 ^ 2": "(^ 2 (^ 3 2))", "8 - 3 - 2": "(- (- 8 3) 2)",
        "2 * -3 ^ 2": "(* 2 (- (^ 3 2)))", "(1 + 2) * 3": "(* (+ 1 2) 3)",
        "1 + 2 * 3 - 4": "(- (+ 1 (* 2 3)) 4)", "-2 * 3": "(* (- 2) 3)", "2 ^ -1": "(^ 2 (- 1))",
        "6 / 3 / 2": "(/ (/ 6 3) 2)",
    ]
    for form in forms {
        let results = try runGuideJS(code: prattCode(language, after: form.anchor), inputs: cases.map(\.key), """
        inputs.map((src) => {
          const toks = src.match(/\\d+|\\S/g);
          let i = 0;
          const peek = () => toks[i] ?? "";
          const next = () => toks[i++] ?? "";
          const at = (x) => peek() === x;
          const fail = (m) => { throw new Error(m); };
          const expect = (x) => (at(x) ? next() : fail(x));
          const isNum = (t) => /^\\d+$/.test(t);
          const bin = (op, l, r) => `(${op} ${l} ${r})`;
          const un = (op, x) => `(${op} ${x})`;
          const parse = new Function("peek", "next", "at", "expect", "fail", "isNum", "bin", "un",
            code + "\\nreturn \(form.entry);");
          const tree = String(parse(peek, next, at, expect, fail, isNum, bin, un));
          return i === toks.length ? tree : "sobrou";
        });
        """)
        #expect(results == cases.map(\.value), "\(language):\(form.anchor)")
    }
}

@Test(arguments: AppLanguage.allCases)
func prattFullImplementationParsesWhatTheChapterShows(_ language: AppLanguage) throws {
    let cases: KeyValuePairs = [
        "1 + 2 * 3": "(+ 1 (* 2 3))", "-2 ^ 2": "(- (^ 2 2))", "-x!": "(- (x !))", "-f(x)": "(- (call f x))",
        "a.b[0](x).c": "(. (call (idx (. a b) 0) x) c)", "a = b = 1 + 2": "(= a (= b (+ 1 2)))",
        "a ? b : c ? d : e": "(? a b (? c d e))", "a ? b = 1 : c": "(? a (= b 1) c)", "f()": "(call f)",
        "1 = 2": "erro", "a < b < c": "erro", "(1 + 2": "erro", "1 2": "erro", "1 + * 2": "erro",
        "3!==6": "erro",
    ]
    let results = try runGuideJS(code: prattCode(language, after: "uma-implementacao-completa"), inputs: cases.map(\.key), """
    const parse = new Function(code + "\\nreturn parse;")();
    const sx = (n) => {
      switch (n.type) {
        case "num": return String(n.value);
        case "id": return n.name;
        case "unary": return `(${n.op} ${sx(n.arg)})`;
        case "postfix": return `(${sx(n.arg)} ${n.op})`;
        case "binary": return `(${n.op} ${sx(n.left)} ${sx(n.right)})`;
        case "call": return `(call ${[n.callee, ...n.args].map(sx).join(" ")})`;
        case "index": return `(idx ${sx(n.object)} ${sx(n.index)})`;
        case "member": return `(. ${sx(n.object)} ${n.name})`;
        case "cond": return `(? ${sx(n.test)} ${sx(n.then)} ${sx(n.else)})`;
        case "assign": return `(= ${sx(n.target)} ${sx(n.value)})`;
      }
    };
    inputs.map((src) => {
      try { return sx(parse(src)); } catch (e) { return e instanceof SyntaxError ? "erro" : String(e); }
    });
    """)
    #expect(results == cases.map(\.value), "\(language)")

    // O núcleo do começo do capítulo, com um lexer mínimo em volta.
    let core: KeyValuePairs = [
        "1 + 2 * 3 - 4": "(- (+ 1 (* 2 3)) 4)", "2 ^ 3 ^ 2": "(^ 2 (^ 3 2))", "-2 * 3": "(* (- 2) 3)",
        "(1 + 2) * 3": "(* (+ 1 2) 3)",
    ]
    let coreResults = try runGuideJS(code: prattCode(language, after: "o-nucleo"), inputs: core.map(\.key), """
    inputs.map((src) => {
      const toks = [...src.matchAll(/\\d+|\\S/g)].map((m) => ({ type: /\\d/.test(m[0]) ? "num" : "op", text: m[0] }));
      toks.push({ type: "eof", text: "" });
      let i = 0;
      const peek = () => toks[i];
      const next = () => toks[i++];
      const fail = (m) => { throw new SyntaxError(m); };
      const expect = (x) => (peek().text === x ? next() : fail(x));
      const parseExpr = new Function("peek", "next", "expect", "fail", code + "\\nreturn parseExpr;")(peek, next, expect, fail);
      const sx = (n) => n.type === "num" ? String(n.value)
        : n.arg ? `(${n.op} ${sx(n.arg)})` : `(${n.op} ${sx(n.left)} ${sx(n.right)})`;
      return sx(parseExpr(0));
    });
    """)
    #expect(coreResults == core.map(\.value), "\(language)")
}
