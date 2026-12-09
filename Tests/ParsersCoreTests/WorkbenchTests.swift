import Foundation
import Testing
@testable import ParsersCore

private let source = "2 * (3 + 4) - 10 / 5"

@Test(arguments: Workbench.Technique.allCases)
func everyTechniqueBuildsTheSameTree(_ technique: Workbench.Technique) throws {
    let run = Workbench.run(source, options: .init(technique: technique))
    #expect(run.error == nil)
    #expect(run.value == 12)
    #expect(run.depth == 4)
    #expect(run.nodes.count == 9)
    let last = try #require(run.events.last)
    #expect(run.sExpression(at: last) == "(− (* 2 (+ 3 4)) (/ 10 5))")
}

@Test func topDownCreatesTheOperatorBeforeItsRightSide() throws {
    let pratt = Workbench.run("1 + 2", options: .init(technique: .pratt))
    let consumedPlus = try #require(pratt.events.first { $0.advancesToken && $0.consumed == 2 })
    #expect(pratt.sExpression(at: consumedPlus) == "(+ 1 ?)")

    let lr = Workbench.run("1 + 2", options: .init(technique: .shiftReduce))
    let shiftedPlus = try #require(lr.events.first { $0.advancesToken && $0.consumed == 2 })
    #expect(lr.sExpression(at: shiftedPlus) == "1")
    #expect(lr.roots(at: try #require(lr.events.last)).count == 1)
}

@Test(arguments: Workbench.Technique.allCases)
func powerAssociativityIsAChoice(_ technique: Workbench.Technique) throws {
    let right = Workbench.run("2 ^ 3 ^ 2", options: .init(technique: technique, powerAssociatesRight: true))
    let left = Workbench.run("2 ^ 3 ^ 2", options: .init(technique: technique, powerAssociatesRight: false))
    #expect(right.value == 512)
    #expect(left.value == 64)
    #expect(Workbench.run("-2 ^ 2", options: .init(technique: technique)).value == -4)
    #expect(Workbench.run("-2 * 3 - -1", options: .init(technique: technique)).value == -5)
}

@Test func prattDecisionsMatchTheDesign() throws {
    let run = Workbench.run("1 + 2 * 3", options: .init(technique: .pratt))
    let decisions = run.events.compactMap(\.decision)
    #expect(decisions.first?.text == "+ 10 ≥ 0 → desce com 11")
    #expect(decisions.contains { $0.text == "* 20 ≥ 11 → desce com 21" })
    let fourth = run.events[3]
    #expect(fourth.stack == ["expr(0)", "expr(11)"])
    #expect(run.sExpression(at: fourth) == "(+ 1 (* 2 ?))")
}

@Test(arguments: Workbench.Technique.allCases)
func errorsPointAtTheToken(_ technique: Workbench.Technique) throws {
    let run = Workbench.run("1 + * 2", options: .init(technique: technique))
    #expect(run.error?.at == 4)
    #expect(run.root == nil)
    #expect(run.events.last?.isError == true)
    #expect(Workbench.run("(1 + 2", options: .init(technique: technique)).error?.message.contains("“)”") == true)
    #expect(Workbench.run("1 2", options: .init(technique: technique)).error != nil)
}

@Test func leftRecursiveGrammarMakesTheDescentLoop() {
    let run = Workbench.run(source, options: .init(technique: .descent, grammarIsLeftRecursive: true))
    #expect(run.error?.message.contains("recursão à esquerda") == true)
    #expect(run.events.dropLast().last?.stack.count == 6)
    #expect(Workbench.run(source, options: .init(technique: .pratt, grammarIsLeftRecursive: true)).value == 12)
}

@Test func stepsByTokenAndByReduction() {
    let run = Workbench.run("1 + 2 * 3", options: .init(technique: .shiftReduce))
    let byToken = run.steps(byToken: true)
    let byReduction = run.steps(byToken: false)
    #expect(byToken.dropLast().count == 5)
    #expect(byReduction.count == 6)
    #expect(byToken.last == run.events.last)
}
