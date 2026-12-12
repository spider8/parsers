import Foundation

/// O que dá para saber de uma gramática EBNF sem gerar o parser.
public struct GrammarAnalysis: Sendable {
    public let rules: [GrammarRule]
    /// Regras que podem começar por si mesmas, direta ou indiretamente.
    public let leftRecursive: [String]
    /// Não terminais usados e nunca definidos.
    public let undefined: [String]
    /// Regras definidas e nunca alcançadas a partir da primeira.
    public let unreachable: [String]
    public let nullable: Set<String>

    public init(rules: [GrammarRule]) {
        self.rules = rules
        let names = rules.map(\.name)
        let defined = Set(names)

        // Anuláveis por ponto fixo: uma regra é anulável se o lado direito pode não ler nada.
        var nullable = Set<String>()
        var changed = true
        while changed {
            changed = false
            for rule in rules where !nullable.contains(rule.name) && Self.leftmost(rule.expr, nullable).nullable {
                nullable.insert(rule.name)
                changed = true
            }
        }
        self.nullable = nullable

        // A → B quando B pode aparecer na ponta esquerda de A. Recursão à esquerda é A
        // alcançar a si mesma nesse grafo.
        var edges: [String: Set<String>] = [:]
        for rule in rules { edges[rule.name, default: []].formUnion(Self.leftmost(rule.expr, nullable).names) }
        func reaches(_ from: String, _ target: String) -> Bool {
            var seen = Set<String>(), queue = Array(edges[from] ?? [])
            while let n = queue.popLast() {
                if n == target { return true }
                if seen.insert(n).inserted { queue.append(contentsOf: edges[n] ?? []) }
            }
            return false
        }
        leftRecursive = names.filter { reaches($0, $0) }

        var used: [String] = []
        for rule in rules { for r in rule.expr.references where !used.contains(r) { used.append(r) } }
        undefined = used.filter { !defined.contains($0) }

        var reached = Set<String>(), queue = names.first.map { [$0] } ?? []
        let byName = Dictionary(rules.map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })
        while let n = queue.popLast() {
            guard reached.insert(n).inserted, let rule = byName[n] else { continue }
            queue.append(contentsOf: rule.expr.references)
        }
        unreachable = names.filter { !reached.contains($0) }
    }

    public init(source: String, language: AppLanguage) throws {
        self.init(rules: try EBNF.parse(source, language: language))
    }

    static func leftmost(_ expr: GrammarExpr, _ nullable: Set<String>) -> (names: Set<String>, nullable: Bool) {
        switch expr {
        case .terminal(let s): return ([], s.isEmpty)
        case .range, .special: return ([], false)
        case .nonterminal(let n): return ([n], nullable.contains(n))
        case .optional(let e), .repetition(let e): return (leftmost(e, nullable).names, true)
        case .choice(let alts):
            var names = Set<String>(), anyNullable = false
            for a in alts {
                let r = leftmost(a, nullable)
                names.formUnion(r.names)
                anyNullable = anyNullable || r.nullable
            }
            return (names, anyNullable)
        case .sequence(let items):
            var names = Set<String>()
            for item in items {
                let r = leftmost(item, nullable)
                names.formUnion(r.names)
                if !r.nullable { return (names, false) }
            }
            return (names, true)
        }
    }
}

/// A gramática da calculadora que a bancada analisa, do jeito que se escreve primeiro:
/// com recursão à esquerda.
public enum CalcGrammar {
    public static let fileName = "calc.gram"

    public static func source(for language: AppLanguage) -> String {
        switch language {
        case .en:
            """
            (* calc.gram: the workbench grammar *)
            expr   = expr ( "+" | "-" ) term | term ;
            term   = term ( "*" | "/" ) power | power ;
            power  = factor "^" power | factor ;
            factor = number | "(" expr ")" | "-" factor ;
            number = "0".."9" { "0".."9" } ;
            """
        case .pt:
            """
            (* calc.gram: a gramática da bancada *)
            expr     = expr ( "+" | "-" ) termo | termo ;
            termo    = termo ( "*" | "/" ) potencia | potencia ;
            potencia = fator "^" potencia | fator ;
            fator    = numero | "(" expr ")" | "-" fator ;
            numero   = "0".."9" { "0".."9" } ;
            """
        }
    }

}
