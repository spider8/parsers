/// Um item de Earley: a produção, o ponto, a posição onde a tentativa começou e a operação que
/// o pôs no conjunto.
public struct EarleyItem: Decodable, Sendable, Hashable {
    public enum Reason: String, Decodable, Sendable {
        case start = "início"
        case predict = "prevê"
        case scan = "lê"
        case complete = "completa"

        public func label(for language: AppLanguage) -> String {
            switch self {
            case .start: language.pick("start", "início")
            case .predict: language.pick("predict", "prevê")
            case .scan: language.pick("scan", "lê")
            case .complete: language.pick("complete", "completa")
            }
        }
    }

    public let lhs: String
    public let rhs: [String]
    public let dot: Int
    public let origin: Int
    public let why: Reason
    /// Quantas vezes o motor tentou pôr o mesmo item no conjunto.
    public let ways: Int

    public var isComplete: Bool { dot == rhs.count }
}

public struct EarleyRun: Decodable, Sendable {
    public let words: [String]
    /// Um conjunto por posição, de 0 até `words.count`.
    public let sets: [[EarleyItem]]
    public let accepted: Bool

    public var firstEmptySet: Int? { sets.firstIndex(where: \.isEmpty) }

    /// A posição que o original mostra ao carregar: o fim, ou o conjunto que ficou vazio.
    public var initialPosition: Int {
        if !accepted, let empty = firstEmptySet { return empty }
        return words.count
    }

    /// O item que prova a aceitação: `S → … •` com origem 0 no último conjunto.
    public func isFinal(_ item: EarleyItem, at position: Int) -> Bool {
        position == words.count && item.lhs == "S" && item.isComplete && item.origin == 0
    }
}

extension GuideEngine {
    /// Roda o Earley do guia com a gramática `S → S "+" S | n`. As palavras vêm separadas por
    /// espaço, como nos exemplos do original.
    public func earley(_ source: String) -> EarleyRun {
        define(Self.earleyBridge)
        let words = source.split(whereSeparator: \.isWhitespace).map(String.init)
        return (try? evaluate("__earley(\(Self.literal(words)))"))
            ?? EarleyRun(words: words, sets: [], accepted: false)
    }

    // O motor guarda só o índice da regra em cada item; aqui ela vira lhs e rhs.
    private static let earleyBridge = """
    function __earley(words) {
      const r = Engine.earley(words);
      return {
        words,
        accepted: r.accepted,
        sets: r.sets.map((set) => set.map((it) => {
          const [lhs, rhs] = r.rules[it.r];
          return { lhs, rhs, dot: it.dot, origin: it.origin, why: it.why, ways: it.ways };
        })),
      };
    }
    """
}
