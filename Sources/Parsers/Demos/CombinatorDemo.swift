import ParsersCore
import SwiftUI

/// "O parser expr como composição de funções": a árvore de combinadores que monta `expr`.
struct CombinatorDemo: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        TreeView(roots: [Self.tree(for: app.language)])
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(app.l(
                "Combinator composition that builds the expr parser",
                "Composição de combinadores que forma o parser expr"
            ))
    }

    // A mesma árvore de initComb no original. Nós tracejados são referências a regras já
    // definidas; a de expr é adiada com lazy.
    private static let enTree = makeTree(for: .en)
    private static let ptTree = makeTree(for: .pt)

    private static func tree(for language: AppLanguage) -> GuideTree {
        language == .en ? enTree : ptTree
    }

    private static func makeTree(for language: AppLanguage) -> GuideTree {
        var next = 0
        func node(_ label: String, _ kind: String, tag: String? = nil, cls: String? = nil, _ children: [GuideTree] = []) -> GuideTree {
            next += 1
            return GuideTree(id: next, label: label, kind: kind, tag: tag, cls: cls, children: children)
        }
        func token(_ t: String, _ kind: String) -> GuideTree { node("\"\(t)\"", kind, tag: "token") }
        func ref(_ name: String) -> GuideTree {
            node(name, "nt", tag: language.pick("reference", "referência"), cls: "is-ghost")
        }
        func fn(_ label: String, tag: String? = nil, _ children: [GuideTree]) -> GuideTree { node(label, "id", tag: tag, children) }

        let term = language.pick("term", "termo")
        let factor = language.pick("factor", "fator")
        let number = language.pick("number", "numero")

        return fn("seq", tag: "expr", [
            fn("seq", tag: term, [
                fn("choice", tag: factor, [
                    node(number, "num", tag: "parser"),
                    fn("seq", [token("(", "punct"), node("expr", "nt", tag: "lazy", cls: "is-ghost"), token(")", "punct")]),
                ]),
                fn("many", [fn("seq", [token("*", "op"), ref(factor)])]),
            ]),
            fn("many", [fn("seq", [token("+", "op"), ref(term)])]),
        ])
    }
}
