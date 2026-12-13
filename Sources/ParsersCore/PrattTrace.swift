import Foundation

/// A implementação completa do capítulo de Pratt rodando um passo por vez, para o diagrama
/// "Siga o laço". Cada passo guarda as chamadas vivas de `parseExpr`, cada uma com o seu
/// `minBp`, o `left` que já montou e o que está esperando, e a comparação `lbp ≥ minBp` quando
/// o laço olhou um token.
public enum PrattTrace {
    public static let prefix: [String: Int] = ["-": 25, "!": 25]
    public static let infix: [String: (left: Int, right: Int)] = [
        "=": (2, 1), "?": (4, 3),
        "==": (6, 7), "!=": (6, 7), "<": (6, 7), "<=": (6, 7), ">": (6, 7), ">=": (6, 7),
        "+": (10, 11), "-": (10, 11), "*": (20, 21), "/": (20, 21), "^": (31, 30),
    ]
    public static let postfix: [String: Int] = ["!": 35, "(": 40, "[": 40, ".": 40]
    static let comparisons: Set<String> = ["==", "!=", "<", "<=", ">", ">="]
    /// Os de dois caracteres primeiro, como no lexer do capítulo.
    static let symbols = ["<=", ">=", "==", "!=", "+", "-", "*", "/", "^", "!", "<", ">", "=", "?", ":", "(", ")", "[", "]", ",", "."]

    /// O lbp de um token quando ele aparece depois de uma expressão pronta.
    public static func leftPower(_ op: String) -> Int? { postfix[op] ?? infix[op]?.left }

    public struct Token: Sendable, Hashable {
        public enum Kind: Sendable { case number, name, op, end, invalid }
        public let kind: Kind
        public let text: String
        public let start: Int
    }

    /// O que o parser fez com um token: abriu uma expressão (nud), continuou uma (led), ou só
    /// fechou ou separou algo que um nud ou um led abriu.
    public enum Role: Sendable, Hashable { case nud, led, punctuation }

    public struct Frame: Sendable, Hashable {
        public let minBp: Int
        /// Quem chamou, sem artigo: "começo", "nud de (", "led de +".
        public let caller: String
        /// A árvore que esta chamada já montou, em S-expressão.
        public var left: String?
        /// O que a chamada está fazendo agora, numa frase curta.
        public var status: String
        /// O nó que espera a chamada de dentro, com □ no lugar do que ela vai devolver.
        var hole: String?
    }

    public struct Comparison: Sendable, Hashable {
        public let token: String
        /// nil quando o token não tem led: um número, `)`, `:`, `,` ou o fim.
        public let leftPower: Int?
        public let minBp: Int

        public var continues: Bool { leftPower.map { $0 >= minBp } ?? false }

        public func text(for language: AppLanguage) -> String {
            let shown = token.isEmpty ? language.pick("end", "fim") : token
            guard let leftPower else {
                return language.pick("\(shown) has no led → return", "\(shown) não tem led → devolve")
            }
            return continues
                ? "\(shown)  lbp \(leftPower) ≥ minBp \(minBp) → led"
                : "\(shown)  lbp \(leftPower) < minBp \(minBp) → " + language.pick("return", "devolve")
        }
    }

    public struct Step: Sendable, Hashable {
        public enum Kind: Sendable { case call, nud, compare, led, close, done, error }
        public let kind: Kind
        /// HTML curto, com <code>.
        public let message: String
        /// Tokens consumidos até aqui.
        public let consumed: Int
        /// A chamada de fora primeiro; a última é a que está rodando.
        public let frames: [Frame]
        public let comparison: Comparison?
        /// A árvore até aqui, com ? onde ainda falta um pedaço.
        public let tree: String
    }

    public struct Run: Sendable {
        public let tokens: [Token]
        public let steps: [Step]
        /// O papel de cada token já consumido, pelo índice.
        public let roles: [Int: Role]
        public let result: String?
        public let error: (message: String, at: Int)?
    }

    public static func lex(_ source: String) -> [Token] {
        var tokens: [Token] = []
        let chars = Array(source)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c.isWhitespace { i += 1; continue }
            var j = i
            if c.isASCII, c.isNumber {
                while j < chars.count, chars[j].isASCII, chars[j].isNumber { j += 1 }
                if j + 1 < chars.count, chars[j] == ".", chars[j + 1].isASCII, chars[j + 1].isNumber {
                    j += 1
                    while j < chars.count, chars[j].isASCII, chars[j].isNumber { j += 1 }
                }
                tokens.append(Token(kind: .number, text: String(chars[i..<j]), start: i))
            } else if c.isASCII, c.isLetter || c == "_" {
                while j < chars.count, chars[j].isASCII, chars[j].isLetter || chars[j].isNumber || chars[j] == "_" { j += 1 }
                tokens.append(Token(kind: .name, text: String(chars[i..<j]), start: i))
            } else if let op = symbols.first(where: { chars[i...].starts(with: $0) }) {
                j = i + op.count
                tokens.append(Token(kind: .op, text: op, start: i))
            } else {
                j = i + 1
                tokens.append(Token(kind: .invalid, text: String(c), start: i))
            }
            i = j
        }
        tokens.append(Token(kind: .end, text: "", start: chars.count))
        return tokens
    }

    public static func run(_ source: String, language: AppLanguage) -> Run {
        let tracer = Tracer(tokens: lex(source), language: language)
        tracer.parse()
        return Run(tokens: tracer.tokens, steps: tracer.steps, roles: tracer.roles, result: tracer.result, error: tracer.failure)
    }
}

/// Um nó já montado, em S-expressão, e se ele pode receber uma atribuição.
private struct Node: CustomStringConvertible {
    let text: String
    var assignable = false

    init(_ text: String, assignable: Bool = false) {
        self.text = text
        self.assignable = assignable
    }

    var description: String { text }
}

private struct Failure: Error {
    let message: String
    let at: Int
}

private final class Tracer {
    typealias Frame = PrattTrace.Frame

    let tokens: [PrattTrace.Token]
    let language: AppLanguage
    var pos = 0
    var frames: [Frame] = []
    var steps: [PrattTrace.Step] = []
    var roles: [Int: PrattTrace.Role] = [:]
    var result: String?
    var failure: (message: String, at: Int)?

    init(tokens: [PrattTrace.Token], language: AppLanguage) {
        self.tokens = tokens
        self.language = language
    }

    private func l(_ en: String, _ pt: String) -> String { language.pick(en, pt) }

    var peek: PrattTrace.Token { tokens[pos] }

    func at(_ text: String) -> Bool { peek.kind == .op && peek.text == text }

    func next(as role: PrattTrace.Role) -> PrattTrace.Token {
        roles[pos] = role
        defer { pos += 1 }
        return tokens[pos]
    }

    func shown(_ t: PrattTrace.Token) -> String { t.kind == .end ? l("end", "fim") : t.text }

    func code(_ text: String) -> String {
        "<code>" + text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;") + "</code>"
    }

    func parse() {
        if let bad = tokens.first(where: { $0.kind == .invalid }) {
            fail(Failure(message: l("unexpected character “\(bad.text)”", "caractere inesperado “\(bad.text)”"), at: bad.start))
            return
        }
        do {
            let ast = try parseExpr(0, caller: l("start", "começo"))
            guard peek.kind == .end else {
                throw Failure(message: l("unexpected “\(peek.text)” after the expression", "sobrou “\(peek.text)” depois da expressão"), at: peek.start)
            }
            result = ast.text
            record(.done, l(
                "Input consumed. The tree is \(code(ast.text)).",
                "Entrada consumida. A árvore é \(code(ast.text))."
            ))
        } catch let error as Failure {
            fail(error)
        } catch {}
    }

    func fail(_ error: Failure) {
        failure = (error.message, error.at)
        record(.error, l("error: ", "erro: ") + error.message)
    }

    // MARK: Registro

    var top: Frame {
        get { frames[frames.count - 1] }
        set { frames[frames.count - 1] = newValue }
    }

    /// A árvore até aqui: o left da chamada que roda, encaixado no buraco de cada chamada de fora.
    var tree: String {
        guard let last = frames.last else { return result ?? "—" }
        var tree = last.hole ?? last.left ?? "?"
        for frame in frames.dropLast().reversed() {
            tree = frame.hole?.replacingOccurrences(of: "□", with: tree) ?? tree
        }
        return tree.replacingOccurrences(of: "□", with: "?")
    }

    func record(_ kind: PrattTrace.Step.Kind, _ message: String, comparison: PrattTrace.Comparison? = nil) {
        steps.append(PrattTrace.Step(
            kind: kind, message: message, consumed: pos, frames: frames, comparison: comparison, tree: tree
        ))
    }

    /// Chama parseExpr de dentro de um nud ou de um led, com o buraco que o resultado vai ocupar.
    func nested(_ minBp: Int, caller: String, hole: String, waiting: String) throws -> Node {
        let saved = top.status
        top.hole = hole
        top.status = waiting
        let value = try parseExpr(minBp, caller: caller)
        top.hole = nil
        top.status = saved
        return value
    }

    func expect(_ text: String) throws {
        guard at(text) else {
            throw Failure(message: l("expected “\(text)” and got “\(shown(peek))”", "esperava “\(text)” e encontrei “\(shown(peek))”"), at: peek.start)
        }
        _ = next(as: .punctuation)
    }

    // MARK: O parser do capítulo

    func parseExpr(_ minBp: Int, caller: String) throws -> Node {
        frames.append(Frame(minBp: minBp, caller: caller, left: nil, status: l("reads an operand: nud", "lê um operando: nud")))
        record(.call, l(
            "The \(caller) calls \(code("parseExpr(\(minBp))")). The first token is always a nud.",
            "O \(caller) chama \(code("parseExpr(\(minBp))")). O primeiro token é sempre um nud."
        ))

        var left = try nud(next(as: .nud))
        top.left = left.text
        top.status = l("in the loop, with left ready", "no laço, com o left pronto")

        while true {
            let op = peek
            let lbp = op.kind == .op ? PrattTrace.leftPower(op.text) : nil
            let comparison = PrattTrace.Comparison(token: op.kind == .end ? "" : op.text, leftPower: lbp, minBp: minBp)
            guard comparison.continues else {
                top.status = l("returns \(left)", "devolve \(left)")
                let why = lbp == nil
                    ? l("\(code(shown(op))) has no led, so this call stops here", "\(code(shown(op))) não tem led, então esta chamada para aqui")
                    : l("\(code(op.text)) pulls left with \(lbp!), less than minBp \(minBp)", "\(code(op.text)) puxa para a esquerda com \(lbp!), menos que o minBp \(minBp)")
                record(.compare, l(
                    "\(why). \(code("parseExpr(\(minBp))")) returns \(code(left.text)) without consuming \(code(shown(op))).",
                    "\(why). \(code("parseExpr(\(minBp))")) devolve \(code(left.text)) sem consumir \(code(shown(op)))."
                ), comparison: comparison)
                frames.removeLast()
                return left
            }
            _ = next(as: .led)
            top.status = l("runs the led of \(op.text)", "roda o led de \(op.text)")
            record(.compare, l(
                "\(code(op.text)) pulls left with \(lbp!) ≥ minBp \(minBp): wins \(code(left.text)). Consumes it and runs its led.",
                "\(code(op.text)) puxa para a esquerda com \(lbp!) ≥ minBp \(minBp): fica com \(code(left.text)). Consome e roda o led."
            ), comparison: comparison)
            left = try led(op, left: left)
            top.left = left.text
            top.status = l("in the loop, with left ready", "no laço, com o left pronto")
            record(.led, l(
                "The led of \(code(op.text)) builds \(code(left.text)), which becomes the new left. Back to the top of the loop.",
                "O led de \(code(op.text)) monta \(code(left.text)), que vira o novo left. De volta ao topo do laço."
            ))
        }
    }

    func nud(_ t: PrattTrace.Token) throws -> Node {
        switch t.kind {
        case .number, .name:
            top.left = t.text
            top.status = l("left is ready", "left pronto")
            record(.nud, l(
                "nud of \(code(t.text)): a leaf. Nothing else to read, \(code("left = \(t.text)")).",
                "nud de \(code(t.text)): uma folha. Nada mais a ler, \(code("left = \(t.text)"))."
            ))
            return Node(t.text, assignable: t.kind == .name)
        case .op where t.text == "(":
            record(.nud, l(
                "nud of \(code("(")): restarts at minBp 0, so any operator fits inside, and then expects \(code(")")).",
                "nud de \(code("(")): recomeça com minBp 0, então qualquer operador cabe dentro, e depois espera \(code(")"))."
            ))
            let inner = try nested(0, caller: l("nud of (", "nud de ("), hole: "□", waiting: l("waits for what is inside (", "espera o que vem dentro de ("))
            try expect(")")
            top.left = inner.text
            record(.close, l(
                "\(code(")")) closes the group. Parentheses do not become a node: \(code("left = \(inner)")).",
                "\(code(")")) fecha o grupo. O parêntese não vira nó: \(code("left = \(inner)"))."
            ))
            return inner
        case .op where PrattTrace.prefix[t.text] != nil:
            let bp = PrattTrace.prefix[t.text]!
            record(.nud, l(
                "nud of prefix \(code(t.text)): its operand is \(code("parseExpr(\(bp))")). Only operators above \(bp) get inside.",
                "nud de \(code(t.text)) prefixo: o operando é \(code("parseExpr(\(bp))")). Só operadores acima de \(bp) entram."
            ))
            let arg = try nested(bp, caller: l("nud of \(t.text)", "nud de \(t.text)"), hole: "(\(t.text) □)", waiting: l("waits for the operand of \(t.text)", "espera o operando de \(t.text)"))
            let node = Node("(\(t.text) \(arg))")
            top.left = node.text
            top.status = l("left is ready", "left pronto")
            record(.nud, l(
                "The nud of \(code(t.text)) wraps its operand: \(code("left = \(node)")).",
                "O nud de \(code(t.text)) embrulha o operando: \(code("left = \(node)"))."
            ))
            return node
        default:
            throw Failure(message: l("expected an operand and got “\(shown(t))”", "esperava um operando e encontrei “\(shown(t))”"), at: t.start)
        }
    }

    func led(_ op: PrattTrace.Token, left: Node) throws -> Node {
        let caller = l("led of \(op.text)", "led de \(op.text)")
        switch op.text {
        case "!":
            return Node("(\(left) !)")
        case "(":
            var args: [Node] = []
            if !at(")") {
                while true {
                    let so = ([left] + args).map(\.text).joined(separator: " ")
                    args.append(try nested(0, caller: caller, hole: "(call \(so) □)", waiting: l("waits for argument \(args.count + 1)", "espera o argumento \(args.count + 1)")))
                    guard at(",") else { break }
                    _ = next(as: .punctuation)
                    top.hole = "(call \(([left] + args).map(\.text).joined(separator: " ")) □)"
                    record(.close, l(
                        "\(code(",")) separates the arguments. The led of \(code("(")) asks for the next one, again at minBp 0.",
                        "\(code(",")) separa os argumentos. O led de \(code("(")) pede o próximo, de novo com minBp 0."
                    ))
                }
            }
            try expect(")")
            return Node("(call " + ([left] + args).map(\.text).joined(separator: " ") + ")")
        case "[":
            let index = try nested(0, caller: caller, hole: "(idx \(left) □)", waiting: l("waits for the index", "espera o índice"))
            try expect("]")
            return Node("(idx \(left) \(index))", assignable: true)
        case ".":
            let name = peek
            guard name.kind == .name else {
                throw Failure(message: l("expected a name after “.”", "depois de “.” esperava um nome"), at: name.start)
            }
            _ = next(as: .punctuation)
            return Node("(. \(left) \(name.text))", assignable: true)
        case "?":
            let then = try nested(0, caller: caller, hole: "(? \(left) □ ?)", waiting: l("waits for the middle of ?:", "espera o meio de ?:"))
            try expect(":")
            top.hole = "(? \(left) \(then) □)"
            record(.close, l(
                "\(code(":")) closes the middle. The end is read with minBp \(PrattTrace.infix["?"]!.right), so another \(code("?")) nests to the right.",
                "\(code(":")) fecha o meio. O fim é lido com minBp \(PrattTrace.infix["?"]!.right), então outro \(code("?")) aninha à direita."
            ))
            let otherwise = try nested(PrattTrace.infix["?"]!.right, caller: caller, hole: "(? \(left) \(then) □)", waiting: l("waits for the end of ?:", "espera o fim de ?:"))
            return Node("(? \(left) \(then) \(otherwise))")
        case "=":
            guard left.assignable else {
                throw Failure(message: l("the left side of “=” cannot be assigned to", "o lado esquerdo de “=” não recebe atribuição"), at: op.start)
            }
            let value = try nested(PrattTrace.infix["="]!.right, caller: caller, hole: "(= \(left) □)", waiting: l("waits for the value of =", "espera o valor de ="))
            return Node("(= \(left) \(value))")
        default:
            let rbp = PrattTrace.infix[op.text]!.right
            let right = try nested(rbp, caller: caller, hole: "(\(op.text) \(left) □)", waiting: l("waits for the right side of \(op.text)", "espera o lado direito de \(op.text)"))
            if PrattTrace.comparisons.contains(op.text), peek.kind == .op, PrattTrace.comparisons.contains(peek.text) {
                throw Failure(message: l("“\(op.text)” and “\(peek.text)” do not chain; use parentheses", "“\(op.text)” e “\(peek.text)” não encadeiam; use parênteses"), at: peek.start)
            }
            return Node("(\(op.text) \(left) \(right))")
        }
    }
}
