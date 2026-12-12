/// A scenario from the comparison table's "my situation" filter: the table rows it highlights
/// (by `data-k` keys) and the note displayed in place of the unfiltered caption.
public struct TechniquePick: Sendable, Hashable {
    public let rows: Set<String>
    public let note: String

    public static func unfiltered(for language: AppLanguage) -> String {
        language.pick(
            "No filter: all techniques visible.",
            "Sem filtro: todas as técnicas à vista."
        )
    }


    /// Keyed by chip id (`data-pick`).
    public static func all(for language: AppLanguage) -> [String: TechniquePick] {
        switch language {
        case .en:
            [
                "lang": TechniquePick(
                    rows: ["rd", "pratt"],
                    note: "Recursive descent for declarations and statements, with Pratt for expressions. That is the combination used by GCC, Clang, V8, Go, and rustc, and the one that gives the most control over error messages and recovery."
                ),
                "dsl": TechniquePick(
                    rows: ["comb", "peg", "rd"],
                    note: "Combinators or a PEG generator solve it in very little code and skip a separate lexer. For something truly small, a hundred-line recursive descent parser works just as well."
                ),
                "expr": TechniquePick(
                    rows: ["pratt"],
                    note: "Calculators, filters, and formulas are Pratt territory: one function and one table."
                ),
                "spec": TechniquePick(
                    rows: ["lr", "ll"],
                    note: "LR generators (Bison, Menhir, Lemon) and LL generators check the grammar and catch ambiguity before the parser even runs. The grammar file doubles as documentation."
                ),
                "editor": TechniquePick(
                    rows: ["glr", "rd"],
                    note: "Tree-sitter (incremental GLR) covers many languages for highlighting and navigation. For a single language needing deep analysis, a resilient recursive descent parser yields better trees on incomplete code."
                ),
                "amb": TechniquePick(
                    rows: ["earley", "glr"],
                    note: "Only generalized parsers accept the grammar as written and return every derivation. Earley needs no table generation; GLR is faster when ambiguity is local."
                ),
            ]
        case .pt:
            [
                "lang": TechniquePick(
                    rows: ["rd", "pratt"],
                    note: "Descida recursiva para declarações e comandos, com Pratt nas expressões. É a combinação de GCC, Clang, V8, Go e rustc, e a que dá mais controle sobre mensagens de erro e recuperação."
                ),
                "dsl": TechniquePick(
                    rows: ["comb", "peg", "rd"],
                    note: "Combinadores ou um gerador PEG resolvem em pouco código e dispensam o lexer separado. Para algo realmente pequeno, uma descida recursiva de cem linhas também serve."
                ),
                "expr": TechniquePick(
                    rows: ["pratt"],
                    note: "Calculadoras, filtros e fórmulas são o território do Pratt: uma função e uma tabela."
                ),
                "spec": TechniquePick(
                    rows: ["lr", "ll"],
                    note: "Geradores LR (Bison, Menhir, Lemon) e LL verificam a gramática e acusam ambiguidade antes de o parser existir. O arquivo da gramática serve de documentação."
                ),
                "editor": TechniquePick(
                    rows: ["glr", "rd"],
                    note: "Tree-sitter (GLR incremental) atende muitas linguagens com realce e navegação. Para uma linguagem só, com análise profunda, uma descida recursiva resiliente produz árvores melhores em código incompleto."
                ),
                "amb": TechniquePick(
                    rows: ["earley", "glr"],
                    note: "Só os generalizados aceitam a gramática como ela é e devolvem todas as leituras. Earley dispensa a geração de tabelas; GLR é mais rápido quando a ambiguidade é local."
                ),
            ]
        }
    }

}
