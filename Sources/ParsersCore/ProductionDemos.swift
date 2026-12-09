// Os dados fixos dos dois diagramas do capítulo "producao", copiados de initErr e initInc.

/// Uma das três estratégias do diagrama "Três estratégias para o mesmo arquivo".
public struct ErrorRecoveryStrategy: Sendable, Identifiable {
    /// Como o original marca cada trecho da fonte.
    public enum Mark: Sendable {
        /// Onde o erro foi detectado (sublinhado).
        case bad
        /// Tokens descartados pela recuperação (riscados).
        case skipped
        /// O que nem chegou a ser analisado (apagado).
        case unread
    }

    public struct Run: Sendable, Hashable {
        public let text: String
        public let mark: Mark?
    }

    public let id: Int
    public let name: String
    public let source: [Run]
    public let diagnostics: [String]
    /// `nil` quando a análise parou sem árvore.
    public let tree: GuideTree?
    public let note: String

    public static let all: [ErrorRecoveryStrategy] = [
        ErrorRecoveryStrategy(
            id: 0,
            name: "Parar",
            source: [.plain("let a = 1 + "), .bad(";"), .plain("\n"), .unread("let b = 2;\nlet c = * 3;")],
            diagnostics: [firstError],
            tree: nil,
            note: "O parser lança uma exceção e acabou. O erro da linha 3 só aparece depois que o da linha 1 for corrigido. Serve para um compilador em lote; em um editor, o arquivo inteiro ficaria sem realce."
        ),
        ErrorRecoveryStrategy(
            id: 1,
            name: "Modo pânico",
            source: [.plain("let a = 1 + "), .bad(";"), .plain("\nlet b = 2;\nlet c = "), .bad("*"), .skipped(" 3"), .plain(";")],
            diagnostics: [firstError, secondError],
            tree: TreeSketch("Program", kind: "nt", [
                TreeSketch("Error", kind: "err", tag: "linha 1"),
                declaration("b", [number("2")]),
                TreeSketch("Error", kind: "err", tag: "linha 3"),
            ]).numbered,
            note: "Ao encontrar um erro, o parser descarta tokens até um ponto de sincronização (aqui, o ponto e vírgula) e recomeça na declaração seguinte. Os dois erros aparecem de uma vez, mas as declarações quebradas viram um nó genérico: o nome «a» e o «1 +» se perdem."
        ),
        ErrorRecoveryStrategy(
            id: 2,
            name: "Resiliente",
            source: [.plain("let a = 1 + "), .bad(";"), .plain("\nlet b = 2;\nlet c = "), .bad("*"), .plain(" 3;")],
            diagnostics: [firstError, secondError],
            tree: TreeSketch("Program", kind: "nt", [
                declaration("a", [
                    TreeSketch("+", kind: "op", [number("1"), TreeSketch("expr", kind: "err", tag: "MISSING", cls: "is-ghost")]),
                ]),
                declaration("b", [number("2")]),
                declaration("c", [TreeSketch("*", kind: "err", tag: "ERROR"), number("3")]),
            ]).numbered,
            note: "O parser nunca desiste. O que falta vira um nó MISSING, o que sobra vira um nó ERROR, e a árvore cobre o arquivo inteiro. O editor continua sabendo que «a», «b» e «c» existem e pode completar, realçar e navegar com duas linhas quebradas."
        ),
    ]

    private static let firstError = "1:13 esperava uma expressão depois de \"+\""
    private static let secondError = "3:9 esperava uma expressão e encontrou \"*\""

    private static func number(_ value: String) -> TreeSketch {
        TreeSketch(value, kind: "num")
    }

    private static func declaration(_ name: String, _ children: [TreeSketch]) -> TreeSketch {
        TreeSketch("let " + name, kind: "kw", tag: "VarDecl", children)
    }
}

extension ErrorRecoveryStrategy.Run {
    static func plain(_ text: String) -> Self { Self(text: text, mark: nil) }
    static func bad(_ text: String) -> Self { Self(text: text, mark: .bad) }
    static func skipped(_ text: String) -> Self { Self(text: text, mark: .skipped) }
    static func unread(_ text: String) -> Self { Self(text: text, mark: .unread) }
}

/// O diagrama "Editar 3 para 30 dentro de g()": a árvore depois da edição.
public enum IncrementalEdit {
    /// Os nós reaproveitados vêm com `is-dim`; os recriados, com `is-fresh`.
    public static let tree: GuideTree = {
        let ret = { (kids: [TreeSketch]) in TreeSketch("return", kind: "kw", kids) }
        return rebuilt("programa", kind: "nt", [
            reused(TreeSketch("fn f", kind: "kw", [ret([TreeSketch("1", kind: "num")])])),
            rebuilt("fn g", kind: "kw", [
                rebuilt("return", kind: "kw", [
                    rebuilt("*", kind: "op", [reused(TreeSketch("x", kind: "id")), rebuilt("30", kind: "num")]),
                ]),
            ]),
            reused(TreeSketch("fn h", kind: "kw", [
                ret([TreeSketch("+", kind: "op", [TreeSketch("y", kind: "id"), TreeSketch("2", kind: "num")])]),
            ])),
        ]).numbered
    }()

    /// Os ids do caminho recriado, da folha 30 até a raiz.
    public static let rebuiltIDs: Set<Int> = {
        func collect(_ t: GuideTree) -> [Int] {
            (t.cls == "is-fresh" ? [t.id] : []) + t.children.flatMap(collect)
        }
        return Set(collect(tree))
    }()

    private static func rebuilt(_ label: String, kind: String, _ children: [TreeSketch] = []) -> TreeSketch {
        TreeSketch(label, kind: kind, cls: "is-fresh", children)
    }

    private static func reused(_ sketch: TreeSketch) -> TreeSketch {
        var s = sketch
        s.cls = "is-dim"
        s.children = s.children.map(reused)
        return s
    }
}
