/// Quantas vezes as regras são chamadas para analisar `((…(1)…))`, com e sem o cache do
/// packrat, para cada profundidade de 1 até a pedida.
public struct PackratPoint: Decodable, Sendable, Hashable, Identifiable {
    public let depth: Int
    public let naive: Int
    public let memo: Int
    /// A entrada analisada, com `depth` pares de parênteses.
    public let src: String

    public var id: Int { depth }
    /// Arredondada como o original, com `Math.round`.
    public var ratio: Int { Int((Double(naive) / Double(memo)).rounded()) }
}

extension GuideEngine {
    public func packratCalls(upTo depth: Int = 12) -> [PackratPoint] {
        define(Self.packratBridge)
        return (try? evaluate("__packrat(\(depth))")) ?? []
    }

    private static let packratBridge = """
    function __packrat(max) {
      const out = [];
      for (let d = 1; d <= max; d++) {
        const memo = Engine.pegCalls(d, true);
        out.push({ depth: d, naive: Engine.pegCalls(d, false).calls, memo: memo.calls, src: memo.src });
      }
      return out;
    }
    """
}
