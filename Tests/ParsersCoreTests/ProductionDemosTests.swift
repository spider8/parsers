import Testing
@testable import ParsersCore

private func ids(_ t: GuideTree) -> [Int] { [t.id] + t.children.flatMap(ids) }
private func labels(_ t: GuideTree) -> [String] { [t.label] + t.children.flatMap(labels) }

@Test func treeSketchNumbersInPreorder() {
    let tree = TreeSketch("a", kind: "nt", [TreeSketch("b", kind: "id", [TreeSketch("c", kind: "num")]), TreeSketch("d", kind: "op")]).numbered
    #expect(ids(tree) == [0, 1, 2, 3])
    #expect(labels(tree) == ["a", "b", "c", "d"])
    #expect(tree.children[0].kind == "id")
}

@Test(arguments: AppLanguage.allCases)
func errorRecoveryStrategiesMatchTheGuide(_ language: AppLanguage) throws {
    let all = ErrorRecoveryStrategy.all(for: language)
    #expect(all.map(\.name) == (language == .en ? ["Stop", "Panic mode", "Resilient"] : ["Parar", "Modo pânico", "Resiliente"]))
    #expect(all.map(\.id) == [0, 1, 2])

    for s in all {
        #expect(s.source.map(\.text).joined() == "let a = 1 + ;\nlet b = 2;\nlet c = * 3;", "\(s.name)")
    }

    let stop = all[0]
    #expect(stop.tree == nil)
    #expect(stop.diagnostics == [language.pick(
        "1:13 expected an expression after \"+\"",
        "1:13 esperava uma expressão depois de \"+\""
    )])
    #expect(stop.source.last?.mark == .unread)

    let panic = try #require(all[1].tree)
    #expect(panic.children.map(\.label) == ["Error", "let b", "Error"])
    #expect(panic.children.map(\.tag) == [language.pick("line 1", "linha 1"), "VarDecl", language.pick("line 3", "linha 3")])
    #expect(all[1].source.contains { $0.mark == .skipped && $0.text == " 3" })

    let resilient = try #require(all[2].tree)
    #expect(resilient.children.map(\.label) == ["let a", "let b", "let c"])
    let missing = resilient.children[0].children[0].children[1]
    #expect(missing.tag == "MISSING" && missing.cls == "is-ghost" && missing.kind == "err")
    #expect(resilient.children[2].children.map(\.tag) == ["ERROR", nil])
    #expect(all[2].diagnostics.count == 2)

    for case let tree? in all.map(\.tree) {
        #expect(Set(ids(tree)).count == tree.nodeCount)
    }
}

@Test(arguments: AppLanguage.allCases)
func incrementalEditRebuildsOnlyThePathToTheEditedLeaf(_ language: AppLanguage) {
    let tree = IncrementalEdit.tree(for: language)
    #expect(tree.nodeCount == 14)
    #expect(Set(ids(tree)).count == tree.nodeCount)

    func path(_ t: GuideTree) -> [String] {
        IncrementalEdit.rebuiltIDs.contains(t.id) ? [t.label] + t.children.flatMap(path) : []
    }
    #expect(path(tree) == [language.pick("program", "programa"), "fn g", "return", "*", "30"])
    #expect(IncrementalEdit.rebuiltIDs.count == 5)

    func reused(_ t: GuideTree) -> [String] { (t.cls == "is-dim" ? [t.label] : []) + t.children.flatMap(reused) }
    #expect(reused(tree) == ["fn f", "return", "1", "x", "fn h", "return", "+", "y", "2"])
}

@Test(arguments: AppLanguage.allCases)
func techniquePicksPointAtRowsOfTheComparisonTable(_ language: AppLanguage) throws {
    let guide = try Guide.load(from: ResourceLocator.directory(for: language))
    let comparativo = try #require(guide.chapter(id: "comparativo"))
    let demo = try #require(comparativo.blocks.compactMap { if case .demo(let d) = $0, d.id == "pick-chips" { d } else { nil } }.first)
    let keys = Set(try #require(demo.table).rows.compactMap(\.key))
    let chips = Set(try #require(demo.options).map { $0[0] })

    let picks = TechniquePick.all(for: language)
    #expect(Set(picks.keys) == chips)
    for (chip, pick) in picks {
        #expect(!pick.rows.isEmpty && pick.rows.isSubset(of: keys), "\(language):\(chip)")
        #expect(!pick.note.isEmpty, "\(language):\(chip)")
    }
    #expect(picks["lang"]?.rows == ["rd", "pratt"])
    #expect(picks["expr"]?.note.contains("Pratt") == true)
}
