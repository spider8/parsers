import Foundation
import JavaScriptCore

/// Roda o motor dos diagramas do guia (Resources/js/guide-engine.js) e devolve os resultados
/// como valores Swift. As entradas são pequenas e as chamadas, síncronas: cada uma leva
/// menos de um milissegundo.
@MainActor
public final class GuideEngine {
    private let context: JSContext

    public private(set) var language: AppLanguage

    public init(jsDirectory: URL = ResourceLocator.jsDirectory, language: AppLanguage) throws {
        self.language = language
        let source = try String(contentsOf: jsDirectory.appendingPathComponent("guide-engine.js"), encoding: .utf8)
        context = JSContext()
        var failure: String?
        context.exceptionHandler = { _, exception in failure = exception?.toString() }
        context.evaluateScript(source, withSourceURL: URL(string: "guide-engine.js"))
        context.evaluateScript(Self.bridge, withSourceURL: URL(string: "guide-bridge.js"))
        context.evaluateScript("Engine.setLang(\(Self.literal(language.rawValue)));")
        if let failure { throw GuideEngineError(message: failure) }
    }

    public func setLanguage(_ language: AppLanguage) {
        self.language = language
        context.evaluateScript("Engine.setLang(\(Self.literal(language.rawValue)));")
    }

    private var defined: Set<String> = []

    /// Instala funções JS extras uma vez só. Cada diagrama traz a sua ponte num arquivo
    /// `GuideEngine+Algo.swift` e chama isto antes de `evaluate`.
    public func define(_ script: String) {
        guard defined.insert(script).inserted else { return }
        context.evaluateScript(script)
    }

    /// Avalia uma expressão JS e decodifica o resultado. A expressão pode usar `Engine` e os
    /// auxiliares da ponte (`__try`, `__lexed`).
    public func evaluate<T: Decodable>(_ expression: String, as: T.Type = T.self) throws -> T {
        var failure: String?
        context.exceptionHandler = { _, exception in failure = exception?.toString() }
        let json = context.evaluateScript("__out(\(expression))")?.toString()
        if let failure { throw GuideEngineError(message: failure) }
        guard let data = json?.data(using: .utf8) else { throw GuideEngineError(message: language.pick("no result", "sem resultado")) }
        return try JSONDecoder().decode(T.self, from: data)
    }

    /// Um valor Swift como literal JS.
    public static func literal(_ value: some Encodable) -> String {
        String(decoding: (try? JSONEncoder().encode(value)) ?? Data("null".utf8), as: UTF8.self)
    }

    public func lex(_ source: String) -> [GuideToken] {
        (try? evaluate("Engine.lex(\(Self.literal(source)))")) ?? []
    }

    public func pratt(_ source: String, operators: OperatorTable = .standard) -> PrattRun {
        do {
            return try evaluate("__pratt(\(Self.literal(source)), \(Self.literal(operators.entries)))")
        } catch {
            return PrattRun(tokens: [], log: [], tree: nil, parenthesized: nil, value: nil, error: GuideParseError(message: "\(error)", at: nil))
        }
    }

    public func recursiveDescent(_ source: String) -> StepTrace<RecursiveDescentStep> {
        (try? evaluate("__trace(Engine.lex(\(Self.literal(source))), (t) => Engine.rdTrace(t))"))
            ?? StepTrace(tokens: [], steps: [], ok: false)
    }

    // Árvores viram objetos com um id estável por nó: o mesmo nó tem o mesmo id em todos os
    // passos de um rastro, e é assim que a interface sabe qual nó acabou de nascer.
    private static let bridge = """
    const __ids = new WeakMap();
    let __nextId = 1;
    const __idOf = (o) => { if (!__ids.has(o)) __ids.set(o, __nextId++); return __ids.get(o); };
    function __out(value) {
      return JSON.stringify(value === undefined ? null : value, (k, v) => {
        if (v instanceof Set) return [...v];
        if (v instanceof Map) return Object.fromEntries(v);
        if (v && typeof v === 'object' && !Array.isArray(v) && 'label' in v && 'kind' in v) return Object.assign({ id: __idOf(v) }, v);
        return v;
      });
    }
    function __try(fn) {
      try { return { value: fn() }; }
      catch (e) {
        if (e instanceof Engine.ParseError) return { error: { message: e.message, at: e.tok ? e.tok.start : null } };
        throw e;
      }
    }
    function __trace(tokens, fn) { return Object.assign({ tokens }, fn(tokens)); }
    const __fmt = (v) => {
      const pt = Engine.getLang() === 'pt';
      if (Number.isNaN(v)) return pt ? 'indefinido' : 'undefined';
      if (!Number.isFinite(v)) return v > 0 ? '∞' : '−∞';
      return v.toLocaleString(pt ? 'pt-BR' : 'en-US', { maximumFractionDigits: 6 });
    };
    function __pratt(src, table) {
      const tokens = Engine.lex(src), log = [];
      const r = __try(() => Engine.pratt(tokens, table, log));
      if (r.error) return { tokens, log, error: r.error };
      const v = Engine.evalAst(r.value);
      return { tokens, log, tree: Engine.astToTree(r.value), parenthesized: Engine.parenthesize(r.value), value: v == null ? null : __fmt(v) };
    }
    """
}

public struct GuideEngineError: Error, CustomStringConvertible {
    public let message: String
    public var description: String { message }
}

public struct GuideToken: Decodable, Sendable, Hashable {
    public enum Kind: String, Decodable, Sendable { case num, id, op, lparen, rparen, bad, eof }
    public let type: Kind
    public let text: String
    public let start: Int
    public let end: Int

    /// Como o original mostra o fim da entrada.
    public var display: String { type == .eof ? "$" : text }

    /// Short category label beneath a token chip.
    public func kindLabel(for language: AppLanguage) -> String {
        switch type {
        case .num: language.pick("number", "número")
        case .id: language.pick("name", "nome")
        case .op: language.pick("operator", "operador")
        case .lparen, .rparen: language.pick("punctuation", "pontuação")
        case .bad: language.pick("invalid", "inválido")
        case .eof: language.pick("end", "fim")
        }
    }

}

public struct GuideParseError: Decodable, Sendable, Hashable {
    public let message: String
    /// Posição na entrada, em caracteres; nil quando o erro não aponta um token.
    public let at: Int?

    public init(message: String, at: Int?) {
        self.message = message
        self.at = at
    }
}

/// Um nó das árvores que o motor monta. `kind` dá a cor: num, id, op, punct, nt, err, eof.
public struct GuideTree: Decodable, Sendable, Hashable, Identifiable {
    public let id: Int
    public let label: String
    public let kind: String
    public let tag: String?
    public let badge: Int?
    /// Marca visual do original: is-ghost, is-dim, is-hidden.
    public let cls: String?
    public let children: [GuideTree]

    private enum CodingKeys: String, CodingKey { case id, label, kind, tag, badge, cls, children }

    public init(id: Int, label: String, kind: String, tag: String? = nil, badge: Int? = nil, cls: String? = nil, children: [GuideTree] = []) {
        self.id = id
        self.label = label
        self.kind = kind
        self.tag = tag
        self.badge = badge
        self.cls = cls
        self.children = children
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        // O motor às vezes guarda números no rótulo.
        if let s = try? c.decode(String.self, forKey: .label) { label = s }
        else {
            let n = try c.decode(Double.self, forKey: .label)
            label = n == n.rounded() && abs(n) < 1e15 ? String(Int(n)) : String(n)
        }
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "nt"
        tag = try c.decodeIfPresent(String.self, forKey: .tag)
        badge = try c.decodeIfPresent(Int.self, forKey: .badge)
        cls = try c.decodeIfPresent(String.self, forKey: .cls)
        children = try c.decodeIfPresent([GuideTree].self, forKey: .children) ?? []
    }

    public var nodeCount: Int { 1 + children.reduce(0) { $0 + $1.nodeCount } }
}

/// Nível (1 a 5) e associatividade de cada operador binário do laboratório de Pratt.
public struct OperatorTable: Sendable, Hashable {
    public struct Entry: Codable, Sendable, Hashable {
        public var lvl: Int
        public var assoc: String

        public var isLeft: Bool { assoc == "L" }
    }

    public static let operators = ["+", "-", "*", "/", "^"]
    public static let prefixPower = 25

    public var entries: [String: Entry]

    public static let standard = OperatorTable(entries: [
        "+": Entry(lvl: 1, assoc: "L"), "-": Entry(lvl: 1, assoc: "L"),
        "*": Entry(lvl: 2, assoc: "L"), "/": Entry(lvl: 2, assoc: "L"),
        "^": Entry(lvl: 3, assoc: "R"),
    ])

    /// As forças à esquerda e à direita, como `bpOf` do motor.
    public func bindingPower(_ op: String) -> (left: Int, right: Int)? {
        guard let e = entries[op] else { return nil }
        return e.isLeft ? (e.lvl * 10, e.lvl * 10 + 1) : (e.lvl * 10 + 1, e.lvl * 10)
    }
}

public struct PrattRun: Decodable, Sendable {
    public struct LogLine: Decodable, Sendable, Hashable {
        public let depth: Int
        public let text: String
    }

    public let tokens: [GuideToken]
    public let log: [LogLine]
    public let tree: GuideTree?
    public let parenthesized: String?
    /// O valor já formatado em pt-BR; nil quando a expressão tem nomes.
    public let value: String?
    public let error: GuideParseError?
}

/// Um rastro passo a passo: os tokens da entrada e os passos que o motor registrou.
public struct StepTrace<Step: Decodable & Sendable>: Decodable, Sendable {
    public let tokens: [GuideToken]
    public let steps: [Step]
    public let ok: Bool
}

public enum StepKind: String, Decodable, Sendable {
    case start, enter, exit, consume, build, accept, error
    case shift, reduce, predict, match, expand
    case other

    public init(from decoder: Decoder) throws {
        self = StepKind(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .other
    }
}

public struct RecursiveDescentStep: Decodable, Sendable {
    public let type: StepKind
    /// HTML curto, com <code>.
    public let msg: String
    public let pos: Int
    public let stack: [String]
    public let roots: [GuideTree]
    public let fresh: GuideTree?
}
