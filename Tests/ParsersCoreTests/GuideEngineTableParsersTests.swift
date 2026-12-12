import Foundation
import Testing
@testable import ParsersCore

@MainActor
@Test func ll1GrammarComesAsPlainData() throws {
    let engine = try GuideEngine(language: .en)
    let ll = try #require(engine.ll1Grammar())
    #expect(ll.start == "E")
    #expect(ll.nonterminals == ["E", "E'", "T", "T'", "F"])
    #expect(ll.terminals == ["num", "+", "*", "(", ")", "$"])
    #expect(ll.conflicts == 0)
    #expect(ll.rules.count == 8)
    #expect(ll.rules[2].text == "E' → ε")
    #expect(ll.rules[2].rhsText == "ε")
    #expect(ll.rule(at: "T'", "+")?.text == "T' → ε")
    #expect(ll.rule(at: "F", "(")?.rhs == ["(", "E", ")"])
    #expect(ll.rule(at: "E", "+") == nil)
    #expect(ll.firstText("E'") == "+  ε")
    #expect(ll.firstText("F") == "(  num")
    #expect(ll.followText("F") == "*  +  $  )")
    #expect(ll.isNonterminal("T'"))
    #expect(!ll.isNonterminal("num"))
}

@MainActor
@Test func ll1TraceMarksTheCellOfEachPrediction() throws {
    let engine = try GuideEngine(language: .en)
    let trace = engine.ll1Trace("1 + 2 * 3")
    #expect(trace.ok)
    #expect(trace.steps.count == 17)
    #expect(trace.tokens.map(\.display) == ["1", "+", "2", "*", "3", "$"])
    let first = try #require(trace.steps.first)
    #expect(first.type == .predict)
    #expect(first.stack == ["$", "E"])
    #expect(first.cell == ParseTableCell(row: "E", column: "num"))
    #expect(trace.steps[2].out == [0, 3])
    // Casar um terminal não consulta a tabela.
    let match = try #require(trace.steps.first { $0.type == .match })
    #expect(match.cell == nil)
    #expect(trace.steps.last?.type == .accept)
}

@MainActor
@Test(arguments: AppLanguage.allCases)
func ll1TraceStopsAtAnEmptyCell(_ language: AppLanguage) throws {
    let engine = try GuideEngine(language: language)
    let trace = engine.ll1Trace("1 + )")
    #expect(!trace.ok)
    let error = try #require(trace.steps.last)
    #expect(error.type == .error)
    #expect(error.cell == ParseTableCell(row: "T", column: ")"))
    #expect(error.out == [0, 3, 7, 5, 1])
    #expect(error.msg.contains(language.pick("cell [T, )] is empty", "a célula [T, )] está vazia")))
}

@MainActor
@Test func slrTablesHaveTwelveStates() throws {
    let engine = try GuideEngine(language: .en)
    let lr = try #require(engine.slrTables())
    #expect(lr.states.count == 12)
    #expect(lr.conflicts == 0)
    #expect(lr.rules.first?.text == "S' → E")
    #expect(lr.rules[4].text == "T → F")
    #expect(lr.action[0]["num"]?.label == "s5")
    #expect(lr.action[0]["+"] == nil)
    #expect(lr.action[1]["$"]?.label == "acc")
    #expect(lr.action[3]["+"]?.label == "r4")
    #expect(lr.goto[0] == ["E": 1, "T": 2, "F": 3])
    #expect(lr.states[0].count == 7)
    #expect(lr.states[0].allSatisfy { $0.dot == 0 })
    #expect(lr.isComplete(SLRTables.Item(rule: 6, dot: 1)))
}

@MainActor
@Test func lrTraceGrowsTheTreeFromTheLeaves() throws {
    let engine = try GuideEngine(language: .en)
    let trace = engine.lrTrace("1 + 2 * 3")
    #expect(trace.ok)
    #expect(trace.steps.map(\.type) == [
        .shift, .reduce, .reduce, .reduce, .shift, .shift, .reduce,
        .reduce, .shift, .shift, .reduce, .reduce, .reduce, .accept,
    ])
    let second = trace.steps[1]
    #expect(second.cell == ParseTableCell(row: 5, column: "+"))
    #expect(second.gotoCell == ParseTableCell(row: 0, column: "F"))
    #expect(second.stack == [LRStep.Entry(state: 0, sym: nil), LRStep.Entry(state: 5, sym: "num")])
    // A folha que acabou de ser empilhada é a mesma que o reduce seguinte pendura em F.
    let leaf = try #require(second.fresh)
    #expect(leaf.label == "1")
    #expect(trace.steps[2].fresh?.label == "F")
    #expect(trace.steps[2].fresh?.children.first?.id == leaf.id)

    let accept = try #require(trace.steps.last)
    #expect(accept.state == 1)
    #expect(accept.roots.count == 1)
    #expect(accept.roots.first?.label == "E")
}

@MainActor
@Test(arguments: AppLanguage.allCases)
func lrTraceReportsWhatFitsInTheState(_ language: AppLanguage) throws {
    let engine = try GuideEngine(language: language)
    let trace = engine.lrTrace("1 + * 2")
    #expect(!trace.ok)
    let error = try #require(trace.steps.last)
    #expect(error.type == .error)
    #expect(error.state == 6)
    #expect(error.cell == ParseTableCell(row: 6, column: "*"))
    #expect(error.msg.contains(language.pick("Only <code>(</code>, <code>num</code> are valid here", "Aqui só cabem <code>(</code>, <code>num</code>")))
}
