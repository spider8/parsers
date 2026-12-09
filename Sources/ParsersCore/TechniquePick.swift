/// Uma situação do "minha situação" do comparativo: as linhas da tabela que ela destaca (pelas
/// chaves `data-k`) e a nota que aparece no lugar do texto sem filtro. Copiado de initPick.
public struct TechniquePick: Sendable, Hashable {
    public let rows: Set<String>
    public let note: String

    public static let unfiltered = "Sem filtro: todas as técnicas à vista."

    /// Pelas chaves dos chips (`data-pick`).
    public static let all: [String: TechniquePick] = [
        "lang": TechniquePick(rows: ["rd", "pratt"], note: "Descida recursiva para declarações e comandos, com Pratt nas expressões. É a combinação de GCC, Clang, V8, Go e rustc, e a que dá mais controle sobre mensagens de erro e recuperação."),
        "dsl": TechniquePick(rows: ["comb", "peg", "rd"], note: "Combinadores ou um gerador PEG resolvem em pouco código e dispensam o lexer separado. Para algo realmente pequeno, uma descida recursiva de cem linhas também serve."),
        "expr": TechniquePick(rows: ["pratt"], note: "Calculadoras, filtros e fórmulas são o território do Pratt: uma função e uma tabela."),
        "spec": TechniquePick(rows: ["lr", "ll"], note: "Geradores LR (Bison, Menhir, Lemon) e LL verificam a gramática e acusam ambiguidade antes de o parser existir. O arquivo da gramática serve de documentação."),
        "editor": TechniquePick(rows: ["glr", "rd"], note: "Tree-sitter (GLR incremental) atende muitas linguagens com realce e navegação. Para uma linguagem só, com análise profunda, uma descida recursiva resiliente produz árvores melhores em código incompleto."),
        "amb": TechniquePick(rows: ["earley", "glr"], note: "Só os generalizados aceitam a gramática como ela é e devolvem todas as leituras. Earley dispensa a geração de tabelas; GLR é mais rápido quando a ambiguidade é local."),
    ]
}
