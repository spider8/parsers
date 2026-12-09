import Testing
@testable import ParsersCore

@Test func orderedChoiceStopsAtTheFirstMatch() {
    let short = OrderedChoice.run(["in", "instanceof"], on: "instanceof")
    #expect(short.attempts.map(\.outcome) == [.matched, .skipped])
    #expect(short.leftover == "stanceof")
    #expect(short.attempts[0].message == "alternativa 1, \"in\": casa 2 caracteres. A escolha termina aqui.")
    #expect(short.attempts[1].message == "alternativa 2, \"instanceof\": nem é tentada")

    let long = OrderedChoice.run(["instanceof", "in"], on: "in")
    #expect(long.attempts.map(\.outcome) == [.failed, .matched])
    #expect(long.leftover.isEmpty)
    #expect(long.attempts[0].message == "alternativa 1, \"instanceof\": não casa. Volta ao início e tenta a próxima.")

    #expect(OrderedChoice.label(OrderedChoice.rules[1]) == "op ← \"instanceof\" / \"in\"")
}

@MainActor
@Test func packratCallsGrowLinearlyAndNaiveTriples() throws {
    let engine = try GuideEngine()
    let points = engine.packratCalls()
    #expect(points.map(\.depth) == Array(1...12))
    #expect(points.map(\.memo) == [4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26])
    #expect(points[0].naive == 16)
    #expect(points[7].naive == 39_364)
    #expect(points[11].naive == 3_188_644)
    #expect(points[7].ratio == 2_187)
    #expect(points[2].src == "(((1)))")
}
