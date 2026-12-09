import SwiftUI

/// A estrutura da barra lateral. Os capítulos seguem o Guia de Parsers; os exercícios vêm do
/// Playground de descida recursiva.
enum Catalog {
    static let fundamentals = NavSection(
        title: "Fundamentos",
        color: Color.adaptive(dark: 0xF5A04A, light: 0x9A5800),
        items: [
            NavItem(route: .chapter("conceito"), title: "O que um parser faz", symbol: "arrow.right"),
            NavItem(route: .chapter("gramaticas"), title: "Gramáticas", symbol: "text.alignleft"),
            NavItem(route: .chapter("familias"), title: "Duas famílias", symbol: "arrow.triangle.branch"),
        ]
    )

    static let techniques = NavSection(
        title: "Técnicas",
        color: Color.adaptive(dark: 0x4CC9C0, light: 0x0B7A6E),
        items: [
            NavItem(route: .chapter("descida-recursiva"), title: "Descida recursiva", symbol: "arrow.down"),
            NavItem(route: .chapter("ll1"), title: "LL(1) por tabela", symbol: "tablecells"),
            NavItem(route: .chapter("pratt"), title: "Pratt", symbol: "chart.bar"),
            NavItem(route: .chapter("lr"), title: "LR e LALR", symbol: "square.stack.3d.up"),
            NavItem(route: .chapter("peg"), title: "PEG e packrat", symbol: "square.grid.2x2"),
            NavItem(route: .chapter("combinadores"), title: "Combinadores", symbol: "curlybraces"),
            NavItem(route: .chapter("generalizados"), title: "Earley e GLR", symbol: "point.3.connected.trianglepath.dotted"),
        ]
    )

    static let build = NavSection(
        title: "Construa seu parser",
        color: Color.adaptive(dark: 0x4A9CF5, light: 0x1F5FBF),
        items: [
            NavItem(route: .grammar, title: "Gramática", symbol: "pencil.line"),
            NavItem(route: .bench, title: "Bancada de parsing", symbol: "point.topleft.down.to.point.bottomright.curvepath"),
            NavItem(route: .chapter("producao"), title: "Erros e recuperação", symbol: "exclamationmark.triangle"),
        ]
    )

    static let reference = NavSection(
        title: "Referência",
        color: Theme.secondary,
        items: [
            NavItem(route: .chapter("comparativo"), title: "Comparativo", symbol: "tablecells"),
            NavItem(route: .chapter("mundo-real"), title: "Quem usa o quê", symbol: "magnifyingglass"),
            NavItem(route: .library, title: "Biblioteca do Scanner", symbol: "books.vertical"),
            NavItem(route: .chapter("glossario"), title: "Glossário", symbol: "book"),
            NavItem(route: .chapter("fontes"), title: "Fontes e leituras", symbol: "link"),
        ]
    )

    /// Exercícios que treinam o assunto de cada capítulo.
    static let practice: [String: [String]] = [
        "conceito": ["hora", "calculadora"],
        "gramaticas": ["subtracao", "precedencia", "potencia"],
        "descida-recursiva": ["literais", "binario", "numero", "parenteses", "setas"],
        "ll1": ["comandos"],
        "pratt": ["operadores", "posfixo"],
        "peg": ["setas"],
        "producao": ["listas", "panico"],
        "mundo-real": ["json", "sql", "mini"],
    ]

    static let exercisesColor = TokenPalette.keyword

    static let readingSections = [fundamentals, techniques]
    static let toolSections = [build, reference]

    /// Capítulos de leitura que contam para o progresso.
    static var chapterCount: Int { chapters.count }

    /// Os capítulos na ordem da barra lateral, para o "próximo capítulo".
    static var chapters: [NavItem] {
        (readingSections + toolSections).flatMap(\.items).filter {
            if case .chapter = $0.route { return true } else { return false }
        }
    }

    static func item(for route: Route) -> (section: NavSection, item: NavItem)? {
        for section in readingSections + toolSections {
            if let item = section.items.first(where: { $0.route == route }) {
                return (section, item)
            }
        }
        return nil
    }
}
