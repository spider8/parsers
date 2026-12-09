import Foundation
import Testing
@testable import ParsersCore

private let book = try! ExerciseBook.load(from: ResourceLocator.directory)
private let runner = ExerciseRunner(sources: try! RuntimeSources.load(from: ResourceLocator.directory))

private func outcomes(_ code: String, _ exercise: Exercise, tests: [ExerciseTest]? = nil) async -> ([TestOutcome], CompileError?) {
    var results: [TestOutcome] = []
    var compileError: CompileError?
    for await event in runner.suite(code: code, exercise: exercise, tests: tests) {
        switch event {
        case .test(let t): results.append(t)
        case .compileFailed(let e): compileError = e
        case .finished: break
        }
    }
    return (results, compileError)
}

@Test func bookLoads() {
    #expect(book.exercises.count == 19)
    #expect(book.modules.count == 5)
    #expect(book.exercises.reduce(0) { $0 + $1.tests.count } == 539)
    #expect(book.reference.count == 9)
}

@Test func watchdogIsAvailable() {
    #expect(Watchdog.isAvailable)
}

@Test(arguments: book.exercises.map(\.id))
func solutionPassesEveryTest(id: String) async {
    let ex = book.exercise(id: id)!
    let (results, compileError) = await outcomes(ex.solution, ex)
    #expect(compileError == nil)
    #expect(results.count == ex.tests.count)
    let failures = results.filter { !$0.passed }
    #expect(failures.isEmpty, "\(id): \(failures.prefix(3).map { "#\($0.index) \($0.why ?? "") \($0.error?.message ?? $0.gotShort ?? "")" })")
}

@Test(arguments: book.exercises.map(\.id))
func starterRunsWithoutCrashing(id: String) async {
    let ex = book.exercise(id: id)!
    let (results, compileError) = await outcomes(ex.starter, ex)
    #expect(compileError == nil)
    #expect(results.count == ex.tests.count)
}

@Test func syntaxErrorPointsAtUserLine() async {
    let ex = book.exercise(id: "hora")!
    let code = "let s: Scanner;\nfunction parse(src: string) {\n  return (;\n}\n"
    let (_, error) = await outcomes(code, ex)
    #expect(error != nil)
    #expect(error?.line == 3)
}

@Test func infiniteLoopTimesOutAndTheNextTestStillRuns() async {
    let ex = book.exercise(id: "hora")!
    let code = """
    function parse(src: string) {
      if (src === '12:30') { while (true) {} }
      return true;
    }
    """
    let tests = Array(ex.tests.prefix(2))
    let started = Date()
    let (results, _) = await outcomes(code, ex, tests: tests)
    #expect(results.count == 2)
    #expect(results[0].error?.fatal == "timeout")
    #expect(results[1].passed)
    #expect(Date().timeIntervalSince(started) < ExerciseRunner.timeLimit + 2)
}

@Test func leftRecursionIsDetected() async {
    let ex = book.exercise(id: "subtracao")!
    let code = """
    let s: Scanner;
    function parse(src: string) { s = new Scanner(src); const v = expr(); s.expectEnd(); return v; }
    function expr(): number { const l = expr(); s.expect('-'); return l - num(); }
    function num(): number { return Number(s.expect(/[0-9]+/)); }
    """
    let (results, _) = await outcomes(code, ex, tests: [ex.tests[0]])
    #expect(results.first?.error?.fatal == "leftrec")
    #expect(results.first?.error?.rule == "expr")
}

@Test func traceRecordsRuleCalls() async {
    let ex = book.exercise(id: "hora")!
    let result = await runner.trace(code: ex.solution, exercise: ex, input: "12:30")
    #expect(result.ok)
    #expect(result.ruleNames.contains("hora"))
    #expect(result.ruleNames.contains("digito"))
    #expect(result.events.count > 8)
    #expect(result.events.first?.first?.number == 1)
}

@Test func traceReportsParseErrorWithUserLine() async {
    let ex = book.exercise(id: "hora")!
    let result = await runner.trace(code: ex.solution, exercise: ex, input: "1x:30")
    #expect(!result.ok)
    #expect(result.error?.kind == "parse")
    #expect(result.error?.pos == 1)
    #expect(result.error?.line != nil)
}

@Test func recoveryExerciseExposesMarks() async {
    let ex = book.exercise(id: "panico")!
    let input = ex.tests.first { $0.output?["erros"]?.array?.isEmpty == false }!.input
    let result = await runner.trace(code: ex.solution, exercise: ex, input: input)
    #expect(result.ok)
    #expect(!result.marks.isEmpty)
}

@Test func jsonParseIsBlockedInJsonExercise() async {
    let ex = book.exercise(id: "json")!
    let code = "function parse(src: string) { return JSON.parse(src); }"
    let (results, _) = await outcomes(code, ex, tests: [ex.tests[0]])
    #expect(results.first?.passed == false)
    #expect(results.first?.error?.message.contains("bloqueado") == true)
}

@Test func callTreeFromTrace() async {
    let ex = book.exercise(id: "hora")!
    let result = await runner.trace(code: ex.solution, exercise: ex, input: "12:30")
    let tree = CallTree(events: result.events, names: result.ruleNames)
    let parse = tree.nodes[tree.roots[0]]
    #expect(parse.rule == "parse")
    #expect(parse.start == 0 && parse.end == 5)
    let hora = tree.nodes[parse.children[0]]
    #expect(hora.rule == "hora")
    #expect(hora.children.count == 4)
    #expect(hora.children.map { tree.nodes[$0].start } == [0, 1, 3, 4])
    #expect(tree.cursor(at: tree.stepCount) == 5)
    #expect(tree.stack(at: 2) == [parse.id, hora.id])
    #expect(hora.callLine > 0)
    let lanes = tree.lanes(includeEmpty: true)
    #expect(lanes.count == 3)
}

@Test func backtrackingSiblingsGetSeparateLanes() async {
    let ex = book.exercise(id: "setas")!
    let input = ex.tests.first { !$0.reject }!.input
    let result = await runner.trace(code: ex.solution, exercise: ex, input: input)
    let tree = CallTree(events: result.events, names: result.ruleNames)
    for lane in tree.lanes(includeEmpty: false) {
        let spans = lane.map { (tree.nodes[$0].start, tree.nodes[$0].end) }.sorted { $0.0 < $1.0 }
        for (a, b) in zip(spans, spans.dropFirst()) { #expect(a.1 <= b.0) }
    }
}
