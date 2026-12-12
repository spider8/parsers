import Foundation
@testable import ParsersCore
import Testing

private let resources = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Resources")

@Test(arguments: AppLanguage.allCases)
func libraryTablesLoad(_ language: AppLanguage) throws {
    let lib = try ScannerLibrary.load(from: ResourceLocator.directory(for: language))
    #expect(lib.methods.count == 10)
    #expect(lib.mistakes.count == 5)
    #expect(lib.pick.last?.code == "s.expectEnd();")
    #expect(lib.tokenStream.first?.tokenStream == "ts.peek(k): Token")
}

@Test(arguments: AppLanguage.allCases)
func everyMethodHasItsSourceExcerpt(_ language: AppLanguage) throws {
    let dir = ResourceLocator.directory(for: language)
    let lib = try ScannerLibrary.load(from: dir)
    let text = try String(contentsOf: dir.appendingPathComponent("scanner.ts"), encoding: .utf8)
    let source = LibrarySource(text: text, language: language)
    for method in lib.methods {
        let excerpt = try #require(source.excerpt(method.key), "\(language):\(method.key) missing excerpt")
        #expect(excerpt.hasPrefix("  /**"), "\(language):\(method.key) missing doc comment")
        #expect(excerpt.hasSuffix("  }"), "\(language):\(method.key) missing closing brace")
    }
    let check = try #require(source.excerpt("Scanner.check"))
    #expect(check.contains("check(p: Pattern): string | null {"))
    #expect(!check.contains("match(p: Pattern)"))
    #expect(source.item("TokenStream")?.isHeader == true)
    #expect(source.excerpt("ParseError")?.contains("constructor(message: string, pos?: number)") == true)
}

@Test func cursorLabLooksAndConsumes() {
    var lab = CursorLab(source: "-42, x", language: .en)
    lab.run(.check, pattern: "-")
    #expect(lab.pos == 0)
    #expect(lab.log[0].result == "\"-\"")
    #expect(lab.highlight?.kind == .look)
    lab.run(.match, pattern: "-")
    #expect(lab.pos == 1)
    lab.run(.expect, pattern: "/[0-9]+/")
    #expect(lab.pos == 3)
    #expect(lab.log[0].call == "s.expect(/[0-9]+/)")
    #expect(lab.log[0].result == "\"42\"")
    #expect(lab.highlight?.range == 1..<3)
    lab.run(.match, pattern: "x")
    #expect(lab.log[0].result == "null")
    #expect(lab.pos == 3)
}

@Test(arguments: AppLanguage.allCases)
func cursorLabErrors(_ language: AppLanguage) {
    var lab = CursorLab(source: "ab ", language: language)
    lab.run(.expect, pattern: "b")
    #expect(lab.log[0].isError)
    #expect(lab.log[0].result == language.pick(
        "ParseError at position 0: expected \"b\", got \"a\"",
        "ParseError na posição 0: esperava \"b\", encontrou \"a\""
    ))
    lab.run(.check, pattern: "/[/")
    #expect(lab.log[0].result == language.pick("invalid pattern", "padrão inválido"))
    lab.run(.next, pattern: "")
    lab.run(.next, pattern: "")
    lab.run(.expectEnd, pattern: "")
    #expect(lab.log[0].result == language.pick(
        "ParseError at position 2: expected end of input, got \" \"",
        "ParseError na posição 2: esperava fim da entrada, encontrou \" \""
    ))
    lab.run(.skipWs, pattern: "")
    lab.run(.expectEnd, pattern: "")
    #expect(!lab.log[0].isError)
    lab.run(.next, pattern: "")
    #expect(lab.log[0].result == language.pick(
        "ParseError: unexpected end of input",
        "ParseError: fim inesperado da entrada"
    ))
    #expect(lab.log.count == 8)
}
