import Foundation

/// Uma chamada de regra registrada pelo runtime.
public struct CallNode: Identifiable, Hashable, Sendable {
    public let id: Int
    public let rule: String
    public let start: Int
    public internal(set) var end: Int
    public let args: String
    /// Linha do código do aluno que fez a chamada (0 se veio de fora dele).
    public let callLine: Int
    public internal(set) var result: String?
    public internal(set) var error: String?
    public internal(set) var threw = false
    public let depth: Int
    public let parent: Int?
    public internal(set) var children: [Int] = []
    /// Passo em que a chamada começa e termina; passo = índice do evento.
    public let enterStep: Int
    public internal(set) var exitStep: Int

    public var isEmpty: Bool { end <= start }
}

/// Árvore de chamadas montada a partir dos eventos de um `TraceResult`.
public struct CallTree: Sendable {
    public let nodes: [CallNode]
    public let roots: [Int]
    /// Total de passos (eventos).
    public let stepCount: Int
    /// Para cada passo, o nó que entrou ou saiu nele.
    public let nodeAtStep: [Int]

    public init(events: [[JSONValue]], names: [String]) {
        var nodes: [CallNode] = []
        var roots: [Int] = []
        var stack: [Int] = []
        var nodeAtStep: [Int] = []
        for (step, e) in events.enumerated() {
            guard let tag = e.first?.int else { continue }
            if tag == 1 {
                let nameIdx = e.count > 1 ? e[1].int ?? 0 : 0
                let start = e.count > 2 ? e[2].int ?? 0 : 0
                let node = CallNode(
                    id: nodes.count,
                    rule: names.indices.contains(nameIdx) ? names[nameIdx] : "?",
                    start: start, end: start,
                    args: e.count > 3 ? e[3].string ?? "" : "",
                    callLine: e.count > 4 ? e[4].int ?? 0 : 0,
                    depth: stack.count,
                    parent: stack.last,
                    enterStep: step,
                    exitStep: events.count
                )
                if let p = stack.last { nodes[p].children.append(node.id) } else { roots.append(node.id) }
                nodes.append(node)
                stack.append(node.id)
                nodeAtStep.append(node.id)
            } else {
                guard let id = stack.popLast() else { nodeAtStep.append(nodeAtStep.last ?? 0); continue }
                nodes[id].end = max(nodes[id].start, e.count > 1 ? e[1].int ?? nodes[id].start : nodes[id].start)
                nodes[id].exitStep = step
                if tag == 2 {
                    nodes[id].threw = true
                    nodes[id].error = e.count > 2 ? e[2].string : nil
                } else if e.count > 2 {
                    nodes[id].result = e[2].string
                }
                nodeAtStep.append(id)
            }
        }
        self.nodes = nodes
        self.roots = roots
        self.stepCount = events.count
        self.nodeAtStep = nodeAtStep
    }

    /// Pilha de chamadas abertas logo depois do passo `step` (0 = nada aconteceu).
    public func stack(at step: Int) -> [Int] {
        nodes.filter { $0.enterStep < step && $0.exitStep >= step }.map(\.id)
    }

    /// Até onde o cursor tinha lido depois do passo `step`.
    public func cursor(at step: Int) -> Int {
        guard step > 0, step <= nodeAtStep.count else { return 0 }
        let n = nodes[nodeAtStep[step - 1]]
        return n.exitStep == step - 1 ? n.end : n.start
    }

    /// Linhas de uma visão em faixas: cada nível de profundidade vira uma ou mais linhas, de
    /// modo que chamadas irmãs que se sobrepõem (tentativas com retrocesso) não se cubram.
    public func lanes(includeEmpty: Bool) -> [[Int]] {
        var rows: [[Int]] = []
        var rowOfDepth: [Int: [Int]] = [:] // profundidade -> índices de linhas
        var rowEnds: [Int: Double] = [:]
        let byDepth = Dictionary(grouping: nodes.filter { includeEmpty || !$0.isEmpty }, by: \.depth)
        for depth in byDepth.keys.sorted() {
            for node in byDepth[depth]!.sorted(by: { ($0.start, $0.enterStep) < ($1.start, $1.enterStep) }) {
                let lo = Double(node.start)
                let hi = node.isEmpty ? lo + 0.6 : Double(node.end)
                var placed = false
                for r in rowOfDepth[depth] ?? [] where (rowEnds[r] ?? 0) <= lo + 0.0001 {
                    rows[r].append(node.id)
                    rowEnds[r] = hi
                    placed = true
                    break
                }
                if !placed {
                    rows.append([node.id])
                    rowOfDepth[depth, default: []].append(rows.count - 1)
                    rowEnds[rows.count - 1] = hi
                }
            }
        }
        return rows
    }
}
