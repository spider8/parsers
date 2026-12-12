import Testing
@testable import ParsersCore

@MainActor
@Test func earleyKeepsBothDerivationsOfTheAmbiguousSum() throws {
    let engine = try GuideEngine(language: .en)
    let run = engine.earley("n + n + n")
    #expect(run.accepted)
    #expect(run.words == ["n", "+", "n", "+", "n"])
    #expect(run.sets.map(\.count) == [2, 2, 3, 4, 4, 6])
    #expect(run.initialPosition == 5)

    let first = try #require(run.sets.first?.first)
    #expect(first.lhs == "S" && first.rhs == ["S", "+", "S"] && first.dot == 0)
    #expect(first.why == .start)

    // S → S + S • com origem 0 chega por dois caminhos, um para cada árvore.
    let finals = run.sets[5].filter { run.isFinal($0, at: 5) }
    #expect(finals.count == 1)
    #expect(finals.first?.ways == 2)
    #expect(finals.first?.why == .complete)
    #expect(run.sets[4].contains { $0.why == .predict && $0.origin == 4 && $0.ways == 3 })
}

@MainActor
@Test func earleyStopsAtTheFirstEmptySet() throws {
    let engine = try GuideEngine(language: .en)
    let run = engine.earley("n + + n")
    #expect(!run.accepted)
    #expect(run.sets.map(\.count) == [2, 2, 3, 0, 0])
    #expect(run.firstEmptySet == 3)
    #expect(run.initialPosition == 3)
    #expect(engine.earley("n +").initialPosition == 2)
}
