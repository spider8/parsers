import Foundation

/// A mesma entrada como árvore concreta (a gramática expr / term / factor ao pé da letra) e
/// como árvore abstrata.
public struct SyntaxTreePair: Decodable, Sendable {
    public let cst: GuideTree
    public let ast: GuideTree
}

/// Um símbolo de uma forma sentencial. `target` marca o que a linha seguinte substitui.
public struct DerivationSymbol: Decodable, Sendable, Hashable {
    public let label: String
    public let kind: String
    public let target: Bool
}

public struct Derivations: Decodable, Sendable {
    public typealias Line = [DerivationSymbol]
    public let left: [Line]
    public let right: [Line]
}

/// Uma das leituras de um texto ambíguo `a o1 b o2 c`.
public struct AmbiguousReading: Decodable, Sendable {
    /// O texto com os parênteses que essa leitura põe.
    public let text: String
    public let tree: GuideTree
    /// O valor já formatado em pt-BR.
    public let value: String
}

/// A árvore de 1 + 2 * 3 numerada nas duas ordens em que um parser pode criar os nós.
public struct BuildOrderTrees: Decodable, Sendable {
    public let topDown: GuideTree
    public let bottomUp: GuideTree
    public let total: Int
}

extension GuideEngine {
    public func syntaxTrees(_ source: String) throws -> SyntaxTreePair {
        define(Self.grammarBridge)
        return try evaluate("__syntaxTrees(\(Self.literal(source)))")
    }

    /// As derivações mais à esquerda e mais à direita, tiradas da árvore que o parser SLR monta.
    public func derivations(of source: String) throws -> Derivations {
        define(Self.grammarBridge)
        return try evaluate("__derivations(\(Self.literal(source)))")
    }

    /// As duas leituras de `a o1 b o2 c`: agrupando à esquerda e agrupando à direita.
    public func readings(_ a: Int, _ o1: String, _ b: Int, _ o2: String, _ c: Int) throws -> [AmbiguousReading] {
        define(Self.grammarBridge)
        let args = [Self.literal(a), Self.literal(o1), Self.literal(b), Self.literal(o2), Self.literal(c)]
        return try evaluate("__readings(\(args.joined(separator: ", ")))")
    }

    /// The simplified ESTree AST for `let total = price * (1 + rate);` (or `preco`/`taxa` in PT).
    public func journeyTree() throws -> GuideTree {
        define(Self.grammarBridge)
        return try evaluate("__journeyTree(Engine.getLang())")
    }

    public func buildOrderTrees() throws -> BuildOrderTrees {
        define(Self.grammarBridge)
        return try evaluate("__orderTrees")
    }

    // As árvores fixas são criadas uma vez só, para manterem os mesmos ids entre chamadas.
    private static let grammarBridge = """
    const __journeyTrees = {};
    function __journeyTree(lang) {
      const key = lang === 'pt' ? 'pt' : 'en';
      if (__journeyTrees[key]) return __journeyTrees[key];
      const id = (name) => ({ tag: 'Identifier', label: name, kind: 'id' });
      const tree = {
        tag: 'VariableDeclaration', label: 'let', kind: 'kw', children: [
          id('total'),
          { tag: 'BinaryExpression', label: '*', kind: 'op', children: [
            id(key === 'pt' ? 'preco' : 'price'),
            { tag: 'BinaryExpression', label: '+', kind: 'op', children: [{ tag: 'Literal', label: '1', kind: 'num' }, id(key === 'pt' ? 'taxa' : 'rate')] },
          ] },
        ],
      };
      __journeyTrees[key] = tree;
      return tree;
    }
    const __orderTrees = (() => {
      const mk = () => {
        const leaf = (t, kind) => ({ label: t, kind });
        const F = (v) => ({ label: 'F', kind: 'nt', children: [leaf(v, 'num')] });
        return {
          label: 'E', kind: 'nt', children: [
            { label: 'T', kind: 'nt', children: [F('1')] },
            leaf('+', 'op'),
            { label: 'E', kind: 'nt', children: [{ label: 'T', kind: 'nt', children: [F('2'), leaf('*', 'op'), { label: 'T', kind: 'nt', children: [F('3')] }] }] },
          ],
        };
      };
      const number = (root, pre) => {
        let k = 0;
        (function walk(n) {
          if (pre) n.badge = ++k;
          (n.children || []).forEach(walk);
          if (!pre) n.badge = ++k;
        })(root);
        return k;
      };
      const topDown = mk(), bottomUp = mk();
      const total = number(topDown, true);
      number(bottomUp, false);
      return { topDown, bottomUp, total };
    })();
    let __slr = null;
    function __derivations(src) {
      __slr = __slr || Engine.buildSLR();
      const tree = Engine.lrTrace(Engine.lex(src), __slr).tree;
      return { left: Engine.derivation(tree, 'left'), right: Engine.derivation(tree, 'right') };
    }
    function __syntaxTrees(src) {
      const toks = Engine.lex(src);
      return { cst: Engine.cst(toks), ast: Engine.astToTree(Engine.pratt(toks)) };
    }
    function __readings(a, o1, b, o2, c) {
      const num = (v) => ({ type: 'num', value: v, text: String(v) });
      const L = { type: 'bin', op: o2, left: { type: 'bin', op: o1, left: num(a), right: num(b) }, right: num(c) };
      const R = { type: 'bin', op: o1, left: num(a), right: { type: 'bin', op: o2, left: num(b), right: num(c) } };
      return [
        { text: `(${a} ${o1} ${b}) ${o2} ${c}`, tree: Engine.astToTree(L), value: __fmt(Engine.evalAst(L)) },
        { text: `${a} ${o1} (${b} ${o2} ${c})`, tree: Engine.astToTree(R), value: __fmt(Engine.evalAst(R)) },
      ];
    }
    """
}

extension GuideTree {
    /// A mesma árvore com os nós de número maior que `step` apagados, como o diagrama de ordem
    /// de construção faz enquanto reproduz.
    public func revealed(upTo step: Int) -> GuideTree {
        GuideTree(
            id: id, label: label, kind: kind, tag: tag, badge: badge,
            cls: (badge ?? 0) > step ? "is-hidden" : cls,
            children: children.map { $0.revealed(upTo: step) }
        )
    }
}
