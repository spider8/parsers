/// A regra `op ← "in" / "instanceof"` (ou na ordem inversa) aplicada a uma palavra, como a
/// escolha ordenada de uma PEG: a primeira alternativa que casar encerra a escolha.
public enum OrderedChoice {
    public static let rules = [["in", "instanceof"], ["instanceof", "in"]]
    public static let inputs = ["instanceof", "in"]

    public static func label(_ alternatives: [String]) -> String {
        "op ← " + alternatives.map { "\"\($0)\"" }.joined(separator: " / ")
    }

    public struct Attempt: Hashable, Sendable {
        public enum Outcome: Sendable { case matched, failed, skipped }

        public let alternative: String
        /// Contada a partir de 1, como no texto.
        public let number: Int
        public let outcome: Outcome

        public func message(for language: AppLanguage) -> String {
            let head = language.pick("alternative \(number), \"\(alternative)\": ", "alternativa \(number), \"\(alternative)\": ")
            switch outcome {
            case .matched:
                return head + language.pick(
                    "matches \(alternative.count) characters. The choice ends here.",
                    "casa \(alternative.count) caracteres. A escolha termina aqui."
                )
            case .failed:
                return head + language.pick(
                    "does not match. Backtracks to the start and tries the next.",
                    "não casa. Volta ao início e tenta a próxima."
                )
            case .skipped:
                return head + language.pick("is never tried", "nem é tentada")
            }
        }

    }

    public struct Run: Hashable, Sendable {
        public let attempts: [Attempt]
        /// O que sobra da entrada depois da escolha; vazio quando ela foi toda consumida.
        public let leftover: String
    }

    public static func run(_ alternatives: [String], on input: String) -> Run {
        var matched: String?
        let attempts = alternatives.enumerated().map { i, alt -> Attempt in
            let outcome: Attempt.Outcome
            if matched != nil {
                outcome = .skipped
            } else if input.hasPrefix(alt) {
                matched = alt
                outcome = .matched
            } else {
                outcome = .failed
            }
            return Attempt(alternative: alt, number: i + 1, outcome: outcome)
        }
        return Run(attempts: attempts, leftover: String(input.dropFirst(matched?.count ?? 0)))
    }
}
