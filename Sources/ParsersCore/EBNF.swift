import Foundation

/// Uma expressão do lado direito de uma regra EBNF.
public indirect enum GrammarExpr: Hashable, Sendable {
    case terminal(String)
    case range(String, String)
    case nonterminal(String)
    /// `? texto livre ?`
    case special(String)
    case sequence([GrammarExpr])
    case choice([GrammarExpr])
    case optional(GrammarExpr)
    case repetition(GrammarExpr)

    /// Não terminais citados, na ordem em que aparecem.
    public var references: [String] {
        switch self {
        case .nonterminal(let n): [n]
        case .terminal, .range, .special: []
        case .sequence(let items), .choice(let items): items.flatMap(\.references)
        case .optional(let e), .repetition(let e): e.references
        }
    }
}

public struct GrammarRule: Hashable, Sendable {
    public let name: String
    public let expr: GrammarExpr
}

public struct EBNFError: Error, Hashable, Sendable, CustomStringConvertible {
    public let message: String
    public let offset: Int
    public let language: AppLanguage

    public init(message: String, offset: Int, language: AppLanguage) {
        self.message = message
        self.offset = offset
        self.language = language
    }

    public var description: String {
        language.pick("\(message) (position \(offset) in grammar)", "\(message) (posição \(offset) da gramática)")
    }
}

/// Lê a EBNF dos exercícios: `nome = alt ;` com `|`, `( )`, `[ ]`, `{ }`, `"x"`, `'x'`,
/// `"a".."z"`, `? texto ?` e comentários `(* … *)`.
public enum EBNF {
    public static func parse(_ source: String, language: AppLanguage) throws -> [GrammarRule] {
        var p = Parser(Array(source), language: language)
        return try p.rules()
    }

    private struct Parser {
        let s: [Character]
        let language: AppLanguage
        var i = 0

        init(_ s: [Character], language: AppLanguage) {
            self.s = s
            self.language = language
        }

        var current: Character? { i < s.count ? s[i] : nil }

        func error(_ en: String, _ pt: String) -> EBNFError {
            EBNFError(message: language.pick(en, pt), offset: i, language: language)
        }

        func starts(_ t: String) -> Bool {
            let chars = Array(t)
            guard i + chars.count <= s.count else { return false }
            return Array(s[i..<(i + chars.count)]) == chars
        }

        mutating func ws() {
            while true {
                while let c = current, c.isWhitespace { i += 1 }
                if starts("(*") {
                    i += 2
                    while i < s.count, !starts("*)") { i += 1 }
                    i = min(s.count, i + 2)
                    continue
                }
                break
            }
        }

        mutating func name() throws -> String {
            guard let c = current, c.isLetter || c == "_" else { throw error("expected a name", "esperava um nome") }
            var out = ""
            while let c = current, c.isLetter || c.isNumber || c == "_" || c == "-" {
                out.append(c)
                i += 1
            }
            return out
        }

        mutating func expect(_ c: Character) throws {
            ws()
            guard current == c else { throw error("expected \(c)", "esperava \(c)") }
            i += 1
        }

        mutating func string() throws -> String {
            let q = current!
            i += 1
            var out = ""
            while let c = current, c != q {
                out.append(c)
                i += 1
            }
            guard current == q else { throw error("unterminated string", "texto sem fim") }
            i += 1
            return out
        }

        mutating func choice() throws -> GrammarExpr {
            var items = [try sequence()]
            ws()
            while current == "|" {
                i += 1
                items.append(try sequence())
                ws()
            }
            return items.count == 1 ? items[0] : .choice(items)
        }

        mutating func sequence() throws -> GrammarExpr {
            var items: [GrammarExpr] = []
            while true {
                ws()
                guard let c = current, !"|)]};".contains(c) else { break }
                items.append(try factor())
            }
            return items.count == 1 ? items[0] : .sequence(items)
        }

        mutating func factor() throws -> GrammarExpr {
            ws()
            guard let c = current else { throw error("grammar ended mid-rule", "gramática terminou no meio de uma regra") }
            switch c {
            case "\"", "'":
                let text = try string()
                ws()
                if starts("..") {
                    i += 2
                    ws()
                    guard current == "\"" || current == "'" else { throw error("expected end of range", "esperava o fim da faixa") }
                    return .range(text, try string())
                }
                return .terminal(text)
            case "?":
                i += 1
                var text = ""
                while let c = current, c != "?" { text.append(c); i += 1 }
                if current == "?" { i += 1 }
                return .special(text.trimmingCharacters(in: .whitespaces))
            case "(":
                i += 1
                let e = try choice()
                try expect(")")
                return e
            case "[":
                i += 1
                let e = try choice()
                try expect("]")
                return .optional(e)
            case "{":
                i += 1
                let e = try choice()
                try expect("}")
                return .repetition(e)
            default:
                return .nonterminal(try name())
            }
        }

        mutating func rules() throws -> [GrammarRule] {
            var out: [GrammarRule] = []
            while true {
                ws()
                if i >= s.count { break }
                let n = try name()
                try expect("=")
                let e = try choice()
                try expect(";")
                out.append(GrammarRule(name: n, expr: e))
            }
            return out
        }
    }
}
