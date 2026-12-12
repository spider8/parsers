import Foundation
import Testing
@testable import ParsersCore

@MainActor
@Test func cstKeepsEveryRuleAndAstOnlyOperators() throws {
    let engine = try GuideEngine(language: .en)
    let paren = try engine.syntaxTrees("(1 + 2) * 3")
    #expect(paren.cst.label == "expr")
    #expect(paren.cst.nodeCount == 16)
    #expect(paren.ast.nodeCount == 5)
    #expect(paren.ast.label == "*")

    // A legenda do guia: em ((7)) são 14 nós contra 1.
    let seven = try engine.syntaxTrees("((7))")
    #expect(seven.cst.nodeCount == 14)
    #expect(seven.ast.nodeCount == 1)
    #expect(seven.ast.kind == "num")

    #expect(throws: GuideEngineError.self) { try engine.syntaxTrees("1 +") }
}

@MainActor
@Test func derivationsMarkTheSymbolToReplace() throws {
    let engine = try GuideEngine(language: .en)
    let d = try engine.derivations(of: "1 + 2 * 3")
    func render(_ line: Derivations.Line) -> String {
        line.map { $0.target ? "[\($0.label)]" : $0.label }.joined(separator: " ")
    }
    #expect(d.left.map(render) == [
        "[E]", "[E] + T", "[T] + T", "[F] + T", "1 + [T]", "1 + [T] * F", "1 + [F] * F", "1 + 2 * [F]", "1 + 2 * 3",
    ])
    #expect(d.right.map(render) == [
        "[E]", "E + [T]", "E + T * [F]", "E + [T] * 3", "E + [F] * 3", "[E] + 2 * 3", "[T] + 2 * 3", "[F] + 2 * 3", "1 + 2 * 3",
    ])
    #expect(d.left.last?.map(\.kind) == ["num", "op", "num", "op", "num"])
}

@MainActor
@Test func ambiguousReadingsGroupBothWays() throws {
    let engine = try GuideEngine(language: .en)
    let minus = try engine.readings(8, "-", 3, "-", 2)
    #expect(minus.map(\.text) == ["(8 - 3) - 2", "8 - (3 - 2)"])
    #expect(minus.map(\.value) == ["3", "7"])
    #expect(minus[0].tree.label == "-")
    #expect(minus[0].tree.children.first?.label == "-")
    #expect(minus[1].tree.children.last?.label == "-")

    let power = try engine.readings(2, "^", 3, "^", 2)
    #expect(power.map(\.value) == ["64", "512"])
}

@MainActor
@Test func buildOrderNumbersPreAndPostOrder() throws {
    let engine = try GuideEngine(language: .en)
    let trees = try engine.buildOrderTrees()
    #expect(trees.total == 13)
    #expect(trees.topDown.badge == 1)
    #expect(trees.bottomUp.badge == 13)
    // A folha 1 é a quinta a nascer de cima para baixo e a primeira de baixo para cima.
    let leafTD = trees.topDown.children[0].children[0].children[0]
    let leafBU = trees.bottomUp.children[0].children[0].children[0]
    #expect(leafTD.label == "1" && leafTD.badge == 4)
    #expect(leafBU.label == "1" && leafBU.badge == 1)

    // Chamadas seguidas devolvem os mesmos nós, para a animação reconhecê-los.
    #expect(try engine.buildOrderTrees().topDown.id == trees.topDown.id)

    let partial = trees.topDown.revealed(upTo: 2)
    #expect(partial.cls == nil)
    #expect(partial.children[0].cls == nil)
    #expect(partial.children[1].cls == "is-hidden")
    #expect(partial.children[0].id == trees.topDown.children[0].id)
}

@MainActor
@Test func journeyTreeIsTheSimplifiedEstree() throws {
    let engine = try GuideEngine(language: .en)
    let tree = try engine.journeyTree()
    #expect(tree.tag == "VariableDeclaration")
    #expect(tree.nodeCount == 7)
    #expect(tree.children.map(\.label) == ["total", "*"])
    #expect(tree.children[1].children[1].children.map(\.tag) == ["Literal", "Identifier"])
}

@Test func grammarSnippetHighlightsLikeTheGuide() {
    let snippet = CodeSnippet(guideGrammar: "S → \"a\" A | ε\nA → id")
    #expect(snippet.text == "S → \"a\" A | ε\nA → id")
    let kinds = snippet.segments.filter { $0.kind != nil }.map { "\($0.text):\($0.kind!)" }
    #expect(kinds == [
        "S:nonterminal", "→:punctuation", "\"a\":terminal", "A:nonterminal", "|:punctuation", "ε:punctuation",
        "A:nonterminal", "→:punctuation", "id:number",
    ])
}
