import ParsersCore
import SwiftUI

/// "O parser expr como composição de funções": a árvore de combinadores que monta `expr`.
struct CombinatorDemo: View {
    var body: some View {
        TreeView(roots: [Self.tree])
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Composição de combinadores que forma o parser expr")
    }

    // A mesma árvore de initComb no original. Nós tracejados são referências a regras já
    // definidas; a de expr é adiada com lazy.
    private static let tree: GuideTree = {
        var next = 0
        func node(_ label: String, _ kind: String, tag: String? = nil, cls: String? = nil, _ children: [GuideTree] = []) -> GuideTree {
            next += 1
            return GuideTree(id: next, label: label, kind: kind, tag: tag, cls: cls, children: children)
        }
        func token(_ t: String, _ kind: String) -> GuideTree { node("\"\(t)\"", kind, tag: "token") }
        func ref(_ name: String) -> GuideTree { node(name, "nt", tag: "referência", cls: "is-ghost") }
        func fn(_ label: String, tag: String? = nil, _ children: [GuideTree]) -> GuideTree { node(label, "id", tag: tag, children) }

        return fn("seq", tag: "expr", [
            fn("seq", tag: "termo", [
                fn("choice", tag: "fator", [
                    node("numero", "num", tag: "parser"),
                    fn("seq", [token("(", "punct"), node("expr", "nt", tag: "lazy", cls: "is-ghost"), token(")", "punct")]),
                ]),
                fn("many", [fn("seq", [token("*", "op"), ref("fator")])]),
            ]),
            fn("many", [fn("seq", [token("+", "op"), ref("termo")])]),
        ])
    }()
}
