import Foundation
import Testing
@testable import ParsersCore

@Test func richTextParsesParagraphsCodeAndLists() {
    let blocks = RichText.parse("<p>Uma <b>regra</b> vira <code>A();</code></p><ul><li>um</li><li>dois &rarr; três</li></ul><pre>x = 1;\ny = 2;</pre>")
    #expect(blocks.count == 3)
    #expect(blocks[0] == .paragraph([
        .text("Uma ", bold: false, italic: false), .text("regra", bold: true, italic: false),
        .text(" vira ", bold: false, italic: false), .code("A();"),
    ]))
    #expect(blocks[1] == .list([[.text("um", bold: false, italic: false)], [.text("dois → três", bold: false, italic: false)]]))
    #expect(blocks[2] == .code("x = 1;\ny = 2;"))
}

@Test func richTextWithoutParagraphTagsIsOneParagraph() {
    let blocks = RichText.parse("Reconheça horários no formato <code>HH:MM</code>.")
    #expect(blocks.count == 1)
    #expect(RichText.plain("a &lt; b") == "a < b")
}

@Test(arguments: AppLanguage.allCases)
func everyExerciseTextParses(_ language: AppLanguage) throws {
    let book = try ExerciseBook.load(from: ResourceLocator.directory(for: language))
    for ex in book.exercises {
        for html in [ex.summary, ex.theory, ex.returns] + ex.hints {
            #expect(!RichText.parse(html).isEmpty, "\(language):\(ex.id)")
            #expect(RichText.plain(html).range(of: #"</?[a-z]+[ >]"#, options: .regularExpression) == nil, "\(language):\(ex.id): leftover tag")
        }
    }
}

private func kinds(_ spans: [HighlightSpan], in text: String) -> [String: HighlightKind] {
    var out: [String: HighlightKind] = [:]
    for s in spans { out[(text as NSString).substring(with: s.range)] = s.kind }
    return out
}

@Test func typeScriptHighlighting() {
    let code = "let s: Scanner; // cursor\nfunction parse(src: string) { return s.expect(/[0-9]+/, 'dígito'); }"
    let k = kinds(Highlighter.typeScript(code), in: code)
    #expect(k["let"] == .keyword)
    #expect(k["Scanner"] == .type)
    #expect(k["// cursor"] == .comment)
    #expect(k["parse"] == .function)
    #expect(k["string"] == .type)
    #expect(k["/[0-9]+/"] == .regex)
    #expect(k["'dígito'"] == .string)
}

@Test func divisionIsNotARegex() {
    let code = "const x = a / b / c;"
    #expect(!Highlighter.typeScript(code).contains { $0.kind == .regex })
}

@Test func ebnfHighlighting() {
    let g = "(* comentário *)\nhora   = digito digito \":\" ;\ndigito = \"0\"..\"9\" ;"
    let k = kinds(Highlighter.ebnf(g), in: g)
    #expect(k["(* comentário *)"] == .comment)
    #expect(k["hora"] == .ruleName)
    #expect(k["\":\""] == .terminal)
}

@Test func valueKeys() {
    let v = "{ op: \"+\", left: { num: 1 } }"
    let k = kinds(Highlighter.value(v), in: v)
    #expect(k["op"] == .key)
    #expect(k["\"+\""] == .string)
    #expect(k["1"] == .number)
}
