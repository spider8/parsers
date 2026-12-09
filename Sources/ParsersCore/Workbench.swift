import Foundation

/// O motor da Bancada de parsing: a linguagem da calculadora (números, + - * / ^, menos
/// unário e parênteses) analisada por três técnicas que chegam à mesma árvore por caminhos
/// diferentes. Cada técnica registra eventos: token consumido, nó completo, decisão. Assim dá
/// para voltar no tempo e ver a árvore só até um passo.
public enum Workbench {
    public enum Technique: String, CaseIterable, Sendable, Codable {
        case descent, pratt, shiftReduce

        public var title: String {
            switch self {
            case .descent: "Descida"
            case .pratt: "Pratt"
            case .shiftReduce: "LR(1)"
            }
        }

        /// Monta a árvore da raiz para as folhas, ou o contrário.
        public var isTopDown: Bool { self != .shiftReduce }
    }

    public struct Options: Sendable, Hashable {
        public var technique: Technique = .pratt
        public var powerAssociatesRight = true
        public var lookahead = 1
        /// A gramática do projeto tem recursão à esquerda: a descida, traduzida ao pé da
        /// letra, entra em laço.
        public var grammarIsLeftRecursive = false

        public init(technique: Technique = .pratt, powerAssociatesRight: Bool = true, lookahead: Int = 1, grammarIsLeftRecursive: Bool = false) {
            self.technique = technique
            self.powerAssociatesRight = powerAssociatesRight
            self.lookahead = lookahead
            self.grammarIsLeftRecursive = grammarIsLeftRecursive
        }

        /// Forças de Pratt: + e - 10·11, * e / 20·21, ^ 31·30 (ou 30·31 se associar à esquerda).
        public func bindingPower(_ op: String) -> (left: Int, right: Int)? {
            switch op {
            case "+", "-": (10, 11)
            case "*", "/": (20, 21)
            case "^": powerAssociatesRight ? (31, 30) : (30, 31)
            default: nil
            }
        }
    }

    public static let prefixPower = 25

    public struct Token: Sendable, Hashable {
        public enum Kind: Sendable { case number, op, open, close, end, invalid }
        public let kind: Kind
        public let text: String
        public let start: Int

        public var label: String {
            switch kind {
            case .number: "NUM"
            case .op: "OP"
            case .open: "ABRE"
            case .close: "FECHA"
            case .end: "EOF"
            case .invalid: "?"
            }
        }
    }

    public struct Node: Sendable, Hashable, Identifiable {
        public let id: Int
        public let label: String
        public let isOperator: Bool
        public fileprivate(set) var children: [Int]
        /// Quantos filhos o nó terá quando estiver completo.
        public let arity: Int
    }

    public struct Decision: Sendable, Hashable {
        public let op: String
        public let leftPower: Int
        public let minPower: Int
        public let rightPower: Int
        public var descends: Bool { leftPower >= minPower }

        public var text: String {
            descends ? "\(op) \(leftPower) ≥ \(minPower) → desce com \(rightPower)"
                : "\(op) \(leftPower) < \(minPower) → devolve"
        }
    }

    public struct Event: Sendable, Hashable {
        /// Olhou o próximo token para decidir, consumindo ou não.
        public let advancesToken: Bool
        /// Completou um nó (uma folha ou um operador com todos os filhos).
        public let completesNode: Bool
        public let message: String
        /// Tokens consumidos até aqui.
        public let consumed: Int
        /// Nós criados até aqui: os de id menor que isto existem neste passo.
        public let created: Int
        /// Nós com todos os filhos até aqui.
        public let completed: Set<Int>
        public let stack: [String]
        public let decision: Decision?
        public let isError: Bool
    }

    public struct Run: Sendable {
        public let source: String
        public let options: Options
        public let tokens: [Token]
        public let nodes: [Node]
        public let events: [Event]
        public let root: Int?
        public let error: (message: String, at: Int)?
        public let elapsed: Duration

        public var value: Double? { root.flatMap(value(of:)) }

        public var depth: Int {
            func depth(_ id: Int) -> Int { 1 + (nodes[id].children.map(depth).max() ?? 0) }
            return root.map(depth) ?? 0
        }

        public func value(of id: Int) -> Double? {
            let node = nodes[id]
            guard node.children.count == node.arity else { return nil }
            if !node.isOperator { return Double(node.label) }
            let args = node.children.map(value(of:))
            guard !args.contains(where: { $0 == nil }) else { return nil }
            let v = args.map { $0! }
            if node.arity == 1 { return -v[0] }
            switch node.label {
            case "+": return v[0] + v[1]
            case "−", "-": return v[0] - v[1]
            case "*": return v[0] * v[1]
            case "/": return v[0] / v[1]
            case "^": return pow(v[0], v[1])
            default: return nil
            }
        }

        /// Os passos de um modo: os que consomem token ou os que completam nó. O último passo
        /// é sempre o estado final.
        public func steps(byToken: Bool) -> [Event] {
            var steps = events.filter { byToken ? $0.advancesToken : $0.completesNode }
            if let last = events.last, steps.last != last { steps.append(last) }
            return steps
        }

        /// As raízes da floresta num passo: nós já criados cujo pai ainda não existe.
        public func roots(at event: Event) -> [Int] {
            var hasParent = Set<Int>()
            for node in nodes where node.id < event.created {
                for c in node.children where c < event.created { hasParent.insert(c) }
            }
            return (0..<event.created).filter { !hasParent.contains($0) }
        }

        /// A árvore como S-expressão, com ? onde falta um filho: (+ 1 (* 2 ?)).
        public func sExpression(at event: Event) -> String {
            func render(_ id: Int) -> String {
                let node = nodes[id]
                guard node.isOperator else { return node.label }
                var parts = node.children.filter { $0 < event.created }.map(render)
                while parts.count < node.arity { parts.append("?") }
                return "(" + ([node.label] + parts).joined(separator: " ") + ")"
            }
            let roots = roots(at: event)
            return roots.isEmpty ? "—" : roots.map(render).joined(separator: " ")
        }
    }

    public static func lex(_ source: String) -> [Token] {
        var tokens: [Token] = []
        let chars = Array(source)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c.isWhitespace { i += 1; continue }
            if c.isNumber {
                var j = i
                while j < chars.count, chars[j].isNumber || (chars[j] == "." && j + 1 < chars.count && chars[j + 1].isNumber) { j += 1 }
                tokens.append(Token(kind: .number, text: String(chars[i..<j]), start: i))
                i = j
                continue
            }
            let kind: Token.Kind = switch c {
            case "+", "-", "*", "/", "^", "−": .op
            case "(": .open
            case ")": .close
            default: .invalid
            }
            tokens.append(Token(kind: kind, text: c == "−" ? "-" : String(c), start: i))
            i += 1
        }
        tokens.append(Token(kind: .end, text: "$", start: chars.count))
        return tokens
    }

    public static func run(_ source: String, options: Options = Options()) -> Run {
        let clock = ContinuousClock()
        let start = clock.now
        let tokens = lex(source)
        let rec = Recorder(tokens: tokens)
        do {
            switch options.technique {
            case .descent:
                if options.grammarIsLeftRecursive { try rec.loopForever() }
                let root = try Descent(rec: rec, options: options).parse()
                rec.finish(root)
            case .pratt:
                let root = try Pratt(rec: rec, options: options).parse()
                rec.finish(root)
            case .shiftReduce:
                let root = try ShiftReduce(rec: rec, options: options).parse()
                rec.finish(root)
            }
        } catch let error as Failure {
            rec.fail(error)
        } catch {}
        let elapsed = clock.now - start
        return Run(
            source: source, options: options, tokens: tokens, nodes: rec.nodes, events: rec.events,
            root: rec.root, error: rec.failure.map { ($0.message, $0.at) }, elapsed: elapsed
        )
    }

    struct Failure: Error {
        let message: String
        let at: Int
    }
}

// MARK: - Registro

private final class Recorder {
    let tokens: [Workbench.Token]
    var pos = 0
    var nodes: [Workbench.Node] = []
    var events: [Workbench.Event] = []
    var stack: [String] = []
    var completed: Set<Int> = []
    var root: Int?
    var failure: Workbench.Failure?

    init(tokens: [Workbench.Token]) { self.tokens = tokens }

    var peek: Workbench.Token { tokens[pos] }

    func next() -> Workbench.Token {
        defer { pos += 1 }
        return tokens[pos]
    }

    func isOp(_ ops: String) -> Bool { peek.kind == .op && ops.contains(peek.text) }

    func leaf(_ token: Workbench.Token) -> Int {
        let id = nodes.count
        nodes.append(Workbench.Node(id: id, label: token.text, isOperator: false, children: [], arity: 0))
        completed.insert(id)
        return id
    }

    func node(_ op: String, children: [Int], arity: Int) -> Int {
        let id = nodes.count
        nodes.append(Workbench.Node(id: id, label: op == "-" && arity == 2 ? "−" : op, isOperator: true, children: children, arity: arity))
        if children.count == arity { completed.insert(id) }
        return id
    }

    func attach(_ child: Int, to parent: Int) {
        nodes[parent].children.append(child)
        if nodes[parent].children.count == nodes[parent].arity { completed.insert(parent) }
    }

    func log(_ message: String, token: Bool = false, completes: Bool = false, decision: Workbench.Decision? = nil, error: Bool = false) {
        events.append(Workbench.Event(
            advancesToken: token, completesNode: completes, message: message, consumed: pos,
            created: nodes.count, completed: completed, stack: stack, decision: decision, isError: error
        ))
    }

    func expected(_ what: String) -> Workbench.Failure {
        let t = peek
        let found = t.kind == .end ? "o fim da entrada" : "“\(t.text)”"
        return Workbench.Failure(message: "esperava \(what) e encontrou \(found)", at: t.start)
    }

    func finish(_ root: Int) {
        guard peek.kind == .end else {
            fail(Workbench.Failure(message: "sobrou “\(peek.text)” depois do fim da expressão", at: peek.start))
            return
        }
        self.root = root
        stack = []
        log("Entrada consumida: a árvore está completa.", completes: true)
    }

    func fail(_ error: Workbench.Failure) {
        failure = error
        log(error.message, error: true)
    }

    /// A descida traduzida de `expr = expr ...`: chama a si mesma sem consumir nada.
    func loopForever() throws {
        for depth in 1...6 {
            stack.append("expr()")
            // Cada chamada olha o mesmo token: conta como passo por token, sem avançar.
            log(depth == 1 ? "expr() começa chamando expr(), como manda a regra" : "expr() chama expr() de novo sem consumir nenhum token", token: true)
        }
        throw Workbench.Failure(message: "a pilha estoura: recursão à esquerda em expr", at: peek.start)
    }
}

// MARK: - Técnicas

private struct Descent {
    let rec: Recorder
    let options: Workbench.Options

    func parse() throws -> Int { try expr() }

    private func frame<T>(_ name: String, _ body: () throws -> T) rethrows -> T {
        rec.stack.append(name + "()")
        defer { rec.stack.removeLast() }
        return try body()
    }

    private func binary(_ name: String, ops: String, operand: () throws -> Int) throws -> Int {
        try frame(name) {
            var left = try operand()
            while rec.isOp(ops) {
                let op = rec.next()
                let node = rec.node(op.text, children: [left], arity: 2)
                rec.log("\(name)() vê <code>\(op.text)</code> no laço, consome e cria o nó antes do lado direito", token: true)
                let right = try operand()
                rec.attach(right, to: node)
                rec.log("\(name)() completa o nó <code>\(rec.nodes[node].label)</code>", completes: true)
                left = node
            }
            return left
        }
    }

    private func expr() throws -> Int { try binary("expr", ops: "+-", operand: term) }
    private func term() throws -> Int { try binary("term", ops: "*/", operand: power) }

    private func power() throws -> Int {
        if !options.powerAssociatesRight { return try binary("potencia", ops: "^", operand: factor) }
        return try frame("potencia") {
            let base = try factor()
            guard rec.isOp("^") else { return base }
            let op = rec.next()
            let node = rec.node(op.text, children: [base], arity: 2)
            rec.log("potencia() vê <code>^</code> e chama potencia() de novo para o expoente: associa à direita", token: true)
            rec.attach(try power(), to: node)
            rec.log("potencia() completa o nó <code>^</code>", completes: true)
            return node
        }
    }

    private func factor() throws -> Int {
        try frame("fator") {
            let t = rec.peek
            switch t.kind {
            case .number:
                let id = rec.leaf(rec.next())
                rec.log("fator() consome <code>\(t.text)</code> e cria uma folha", token: true, completes: true)
                return id
            case .open:
                _ = rec.next()
                rec.log("fator() consome <code>(</code> e analisa a expressão de dentro", token: true)
                let inner = try expr()
                guard rec.peek.kind == .close else { throw rec.expected("“)”") }
                _ = rec.next()
                rec.log("fator() consome <code>)</code>: o parêntese não vira nó", token: true)
                return inner
            case .op where t.text == "-":
                _ = rec.next()
                let node = rec.node("-", children: [], arity: 1)
                rec.log("fator() vê <code>-</code> prefixo e cria o nó do menos unário", token: true)
                rec.attach(try power(), to: node)
                rec.log("fator() completa o menos unário", completes: true)
                return node
            default:
                throw rec.expected("um número, “(” ou “-”")
            }
        }
    }
}

private struct Pratt {
    let rec: Recorder
    let options: Workbench.Options

    func parse() throws -> Int { try expr(0) }

    private func expr(_ minPower: Int) throws -> Int {
        rec.stack.append("expr(\(minPower))")
        defer { rec.stack.removeLast() }

        var lhs: Int
        let t = rec.peek
        switch t.kind {
        case .number:
            lhs = rec.leaf(rec.next())
            rec.log("expr(\(minPower)) lê o operando <code>\(t.text)</code>", token: true, completes: true)
        case .open:
            _ = rec.next()
            rec.log("<code>(</code> recomeça com força 0", token: true)
            lhs = try expr(0)
            guard rec.peek.kind == .close else { throw rec.expected("“)”") }
            _ = rec.next()
            rec.log("<code>)</code> fecha o grupo", token: true)
        case .op where t.text == "-":
            _ = rec.next()
            lhs = rec.node("-", children: [], arity: 1)
            rec.log("<code>-</code> prefixo: o operando é expr(\(Workbench.prefixPower))", token: true)
            rec.attach(try expr(Workbench.prefixPower), to: lhs)
            rec.log("o menos unário está completo", completes: true)
        default:
            throw rec.expected("um número, “(” ou “-”")
        }

        while true {
            let op = rec.peek
            guard op.kind == .op, let bp = options.bindingPower(op.text) else {
                if op.kind == .op || op.kind == .invalid { throw rec.expected("um operador conhecido") }
                let seen = op.kind == .end ? "o fim" : "<code>\(op.text)</code>"
                rec.log("expr(\(minPower)) vê \(seen): não é operador, devolve o que tem")
                break
            }
            let decision = Workbench.Decision(op: op.text, leftPower: bp.left, minPower: minPower, rightPower: bp.right)
            guard decision.descends else {
                rec.log("vê <code>\(op.text)</code> com força \(bp.left) < \(minPower): devolve o que tem", decision: decision)
                break
            }
            _ = rec.next()
            let node = rec.node(op.text, children: [lhs], arity: 2)
            rec.log("vê <code>\(op.text)</code> com força \(bp.left) ≥ \(minPower): consome e desce com \(bp.right)", token: true, decision: decision)
            rec.attach(try expr(bp.right), to: node)
            rec.log("o nó <code>\(rec.nodes[node].label)</code> recebe o lado direito", completes: true)
            lhs = node
        }
        return lhs
    }
}

/// Empilha e reduz, decidindo pela precedência do operador no topo contra o que vem a seguir:
/// é como o yacc resolve uma gramática de expressões com %left e %right.
private struct ShiftReduce {
    let rec: Recorder
    let options: Workbench.Options

    private enum Item {
        case node(Int)
        case op(String, unary: Bool)
        case open
    }

    func parse() throws -> Int {
        var stack: [Item] = []
        func sync() {
            rec.stack = stack.map {
                switch $0 {
                case .node(let id): rec.nodes[id].isOperator ? "E" : rec.nodes[id].label
                case .op(let s, let unary): unary ? "-u" : s
                case .open: "("
                }
            }
        }
        func level(_ op: String, unary: Bool) -> Int {
            if unary { return 25 }
            return options.bindingPower(op).map { $0.left / 10 * 10 } ?? 0
        }
        /// O operador no topo (abaixo do operando) sai antes do que vem a seguir?
        func shouldReduce(before next: Workbench.Token) -> Bool {
            guard case .node? = stack.last, stack.count >= 2, case .op(let top, let unary) = stack[stack.count - 2] else { return false }
            guard next.kind == .op, let incoming = options.bindingPower(next.text) else { return true }
            let topLevel = level(top, unary: unary), nextLevel = incoming.left / 10 * 10
            if topLevel != nextLevel { return topLevel > nextLevel }
            return !(top == "^" && options.powerAssociatesRight)
        }
        func reduce() {
            guard case .node(let right) = stack.removeLast(), case .op(let op, let unary) = stack.removeLast() else { return }
            if unary {
                let id = rec.node("-", children: [right], arity: 1)
                stack.append(.node(id))
                sync()
                rec.log("reduz <code>- E</code> para o menos unário", completes: true)
                return
            }
            guard case .node(let left) = stack.removeLast() else { return }
            let id = rec.node(op, children: [left, right], arity: 2)
            stack.append(.node(id))
            sync()
            rec.log("reduz <code>E \(op) E</code>: o nó nasce depois dos dois lados", completes: true)
        }

        while true {
            let t = rec.peek
            while shouldReduce(before: t) { reduce() }
            switch t.kind {
            case .number:
                if case .node? = stack.last { throw rec.expected("um operador") }
                let id = rec.leaf(rec.next())
                stack.append(.node(id))
                sync()
                rec.log("empilha <code>\(t.text)</code> e reduz a folha", token: true, completes: true)
            case .op:
                let afterOperand: Bool = if case .node? = stack.last { true } else { false }
                if !afterOperand && t.text != "-" { throw rec.expected("um número, “(” ou “-”") }
                guard options.bindingPower(t.text) != nil else { throw rec.expected("um operador conhecido") }
                _ = rec.next()
                stack.append(.op(t.text, unary: !afterOperand))
                sync()
                rec.log(afterOperand ? "empilha <code>\(t.text)</code>: ainda falta o lado direito" : "empilha <code>-</code> prefixo", token: true)
            case .open:
                if case .node? = stack.last { throw rec.expected("um operador") }
                _ = rec.next()
                stack.append(.open)
                sync()
                rec.log("empilha <code>(</code>", token: true)
            case .close:
                guard stack.count >= 2, case .node(let inner) = stack[stack.count - 1], case .open = stack[stack.count - 2] else {
                    throw rec.expected("um operando")
                }
                _ = rec.next()
                stack.removeLast(2)
                stack.append(.node(inner))
                sync()
                rec.log("<code>)</code> fecha o grupo: tira os parênteses da pilha", token: true)
            case .end:
                guard stack.count == 1, case .node(let root) = stack[0] else {
                    if stack.contains(where: { if case .open = $0 { true } else { false } }) { throw rec.expected("“)”") }
                    throw rec.expected("um operando")
                }
                return root
            case .invalid:
                throw rec.expected("um número ou operador")
            }
        }
    }
}
