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

@Test func errorRecoveryStrategiesMatchTheGuide() throws {
    let all = ErrorRecoveryStrategy.all
    #expect(all.map(\.name) == ["Parar", "Modo pânico", "Resiliente"])
    #expect(all.map(\.id) == [0, 1, 2])

    // As três mostram o mesmo arquivo.
    for s in all {
        #expect(s.source.map(\.text).joined() == "let a = 1 + ;\nlet b = 2;\nlet c = * 3;", "\(s.name)")
    }

    let stop = all[0]
    #expect(stop.tree == nil)
    #expect(stop.diagnostics == ["1:13 esperava uma expressão depois de \"+\""])
    #expect(stop.source.last?.mark == .unread)

    let panic = try #require(all[1].tree)
    #expect(panic.children.map(\.label) == ["Error", "let b", "Error"])
    #expect(panic.children.map(\.tag) == ["linha 1", "VarDecl", "linha 3"])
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

@Test func incrementalEditRebuildsOnlyThePathToTheEditedLeaf() {
    let tree = IncrementalEdit.tree
    #expect(tree.nodeCount == 14)
    #expect(Set(ids(tree)).count == tree.nodeCount)

    func path(_ t: GuideTree) -> [String] {
        IncrementalEdit.rebuiltIDs.contains(t.id) ? [t.label] + t.children.flatMap(path) : []
    }
    #expect(path(tree) == ["programa", "fn g", "return", "*", "30"])
    #expect(IncrementalEdit.rebuiltIDs.count == 5)

    // O resto foi reaproveitado, inclusive o x ao lado do 30.
    func reused(_ t: GuideTree) -> [String] { (t.cls == "is-dim" ? [t.label] : []) + t.children.flatMap(reused) }
    #expect(reused(tree) == ["fn f", "return", "1", "x", "fn h", "return", "+", "y", "2"])
}

@Test func techniquePicksPointAtRowsOfTheComparisonTable() throws {
    let guide = try Guide.load(from: ResourceLocator.directory)
    let comparativo = try #require(guide.chapter(id: "comparativo"))
    let demo = try #require(comparativo.blocks.compactMap { if case .demo(let d) = $0, d.id == "pick-chips" { d } else { nil } }.first)
    let keys = Set(try #require(demo.table).rows.compactMap(\.key))
    let chips = Set(try #require(demo.options).map { $0[0] })

    #expect(Set(TechniquePick.all.keys) == chips)
    for (chip, pick) in TechniquePick.all {
        #expect(!pick.rows.isEmpty && pick.rows.isSubset(of: keys), "\(chip)")
        #expect(!pick.note.isEmpty, "\(chip)")
    }
    #expect(TechniquePick.all["lang"]?.rows == ["rd", "pratt"])
    #expect(TechniquePick.all["expr"]?.note == "Calculadoras, filtros e fórmulas são o território do Pratt: uma função e uma tabela.")
}
