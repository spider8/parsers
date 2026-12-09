import Foundation

extension GuideEngine {
    /// A tabela LL(1) da gramática transformada (E, E', T, T', F), com FIRST e FOLLOW.
    public func ll1Grammar() -> LL1Grammar? {
        define(Self.ll1Bridge)
        return try? evaluate("__ll1Grammar()")
    }

    public func ll1Trace(_ source: String) -> StepTrace<LL1Step> {
        define(Self.ll1Bridge)
        return (try? evaluate("__trace(Engine.lex(\(Self.literal(source))), (t) => Engine.ll1Trace(t, __ll1))"))
            ?? StepTrace(tokens: [], steps: [], ok: false)
    }

    // buildLL1 devolve funções e Sets; a ponte entrega só os dados, já na ordem do guia.
    private static let ll1Bridge = """
    const __ll1 = Engine.buildLL1();
    function __ll1Grammar() {
      const ll = __ll1, per = (f) => Object.fromEntries(ll.nts.map((A) => [A, f(A)]));
      return {
        start: ll.start,
        terminals: Engine.LL_TERMS,
        nonterminals: ll.nts,
        rules: ll.rules.map((r) => ({ lhs: r[0], rhs: r[1], text: Engine.ruleText(r) })),
        table: ll.table,
        first: per((A) => [...ll.first[A]]),
        follow: per((A) => [...ll.follow[A]]),
        nullable: per((A) => ll.nullable[A]),
        conflicts: ll.conflicts.length,
      };
    }
    """
}

public struct ProductionRule: Decodable, Sendable, Hashable {
    public let lhs: String
    public let rhs: [String]
    /// "A → α", ou "A → ε" quando o lado direito é vazio.
    public let text: String

    public var rhsText: String { rhs.isEmpty ? "ε" : rhs.joined(separator: " ") }
}

public struct LL1Grammar: Decodable, Sendable {
    public let start: String
    public let terminals: [String]
    public let nonterminals: [String]
    public let rules: [ProductionRule]
    /// Linha (não-terminal) → coluna (terminal) → índice da regra.
    public let table: [String: [String: Int]]
    public let first: [String: [String]]
    public let follow: [String: [String]]
    public let nullable: [String: Bool]
    public let conflicts: Int

    public func isNonterminal(_ symbol: String) -> Bool { nonterminals.contains(symbol) }

    public func rule(at row: String, _ column: String) -> ProductionRule? {
        table[row]?[column].map { rules[$0] }
    }

    /// FIRST como o guia mostra: o conjunto, mais ε quando o não-terminal some.
    public func firstText(_ nt: String) -> String {
        ((first[nt] ?? []) + (nullable[nt] == true ? ["ε"] : [])).joined(separator: "  ")
    }

    public func followText(_ nt: String) -> String {
        (follow[nt] ?? []).joined(separator: "  ")
    }
}

/// Uma célula de tabela de análise: a linha (não-terminal ou estado) e a coluna (símbolo).
public struct ParseTableCell<Row: Decodable & Sendable & Hashable>: Decodable, Sendable, Hashable {
    public let row: Row
    public let column: String

    public init(row: Row, column: String) {
        self.row = row
        self.column = column
    }

    // O motor guarda a célula como o par [linha, coluna].
    public init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        row = try c.decode(Row.self)
        column = try c.decode(String.self)
    }
}

public struct LL1Step: Decodable, Sendable {
    public let type: StepKind
    public let msg: String
    /// O fundo primeiro: o topo é o último.
    public let stack: [String]
    public let pos: Int
    /// As regras já aplicadas, na ordem da derivação mais à esquerda.
    public let out: [Int]
    /// A célula consultada; nil quando o passo casa um terminal.
    public let cell: ParseTableCell<String>?
}
