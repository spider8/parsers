import Foundation
import Testing
@testable import ParsersCore

@Test func ebnfParsesExerciseGrammar() throws {
    let rules = try EBNF.parse("(* sequência *)\nhora   = digito digito \":\" digito digito ;\ndigito = \"0\"..\"9\" ;")
    #expect(rules.map(\.name) == ["hora", "digito"])
    #expect(rules[0].expr == .sequence([.nonterminal("digito"), .nonterminal("digito"), .terminal(":"), .nonterminal("digito"), .nonterminal("digito")]))
    #expect(rules[1].expr == .range("0", "9"))
}

@Test func ebnfOperators() throws {
    let rules = try EBNF.parse("lista = \"[\" [ item { \",\" item } ] \"]\" | ? vazio ? ;")
    guard case .choice(let alts) = rules[0].expr else { Issue.record("esperava alternativa"); return }
    #expect(alts.count == 2)
    #expect(alts[1] == .special("vazio"))
    guard case .sequence(let seq) = alts[0], case .optional(.sequence(let inner)) = seq[1] else { Issue.record("forma errada"); return }
    #expect(inner[1] == .repetition(.sequence([.terminal(","), .nonterminal("item")])))
}

@Test func ebnfReportsErrors() {
    #expect(throws: EBNFError.self) { try EBNF.parse("a = b") }
    #expect(throws: EBNFError.self) { try EBNF.parse("a = \"x ;") }
}

@Test func everyExerciseGrammarParses() throws {
    let book = try ExerciseBook.load(from: ResourceLocator.directory)
    for ex in book.exercises {
        let rules = try EBNF.parse(ex.grammar)
        #expect(!rules.isEmpty, "\(ex.id)")
        for rule in rules {
            let d = Railroad.diagram(for: rule.expr)
            #expect(d.size.width > 0 && d.size.height > 0)
            #expect(d.boxes.allSatisfy { $0.rect.minX >= 0 && $0.rect.maxX <= d.size.width && $0.rect.minY >= 0 && $0.rect.maxY <= d.size.height }, "\(ex.id).\(rule.name)")
        }
    }
}

@Test func longSequencesWrap() throws {
    let rules = try EBNF.parse("r = " + (1...30).map { "\"tok\($0)\"" }.joined(separator: " ") + " ;")
    let d = Railroad.diagram(for: rules[0].expr, maxWidth: 400)
    #expect(d.size.width <= 440)
    #expect(d.boxes.count == 30)
}

@Test func calcGrammarIsLeftRecursiveInExprAndTermo() throws {
    let analysis = try GrammarAnalysis(source: CalcGrammar.source)
    #expect(analysis.rules.count == 5)
    #expect(analysis.leftRecursive == ["expr", "termo"])
    #expect(analysis.undefined.isEmpty)
    #expect(analysis.unreachable.isEmpty)
}

@Test func leftRecursionThroughNullablePrefixAndIndirection() throws {
    let indirect = try GrammarAnalysis(source: "a = b \"x\" ; b = [ \"y\" ] a | \"z\" ;")
    #expect(indirect.leftRecursive == ["a", "b"])
    let loop = try GrammarAnalysis(source: "lista = item { \",\" item } ; item = \"n\" ; solta = \"s\" ; ")
    #expect(loop.leftRecursive.isEmpty)
    #expect(loop.unreachable == ["solta"])
    #expect(try GrammarAnalysis(source: "a = b ;").undefined == ["b"])
}
