import ParsersCore
import SwiftUI

/// Sidebar structure. Chapters follow the Parsers Guide; exercises come from the recursive descent playground.
enum Catalog {
    static func fundamentals(for language: AppLanguage) -> NavSection {
        NavSection(
            title: language.pick("Fundamentals", "Fundamentos"),
            color: Color.adaptive(dark: 0xF5A04A, light: 0x9A5800),
            items: [
                NavItem(route: .chapter("conceito"), title: language.pick("What a parser does", "O que um parser faz"), symbol: "arrow.right"),
                NavItem(route: .chapter("gramaticas"), title: language.pick("Grammars", "Gramáticas"), symbol: "text.alignleft"),
                NavItem(route: .chapter("familias"), title: language.pick("Two families", "Duas famílias"), symbol: "arrow.triangle.branch"),
            ]
        )
    }

    static func techniques(for language: AppLanguage) -> NavSection {
        NavSection(
            title: language.pick("Techniques", "Técnicas"),
            color: Color.adaptive(dark: 0x4CC9C0, light: 0x0B7A6E),
            items: [
                NavItem(route: .chapter("descida-recursiva"), title: language.pick("Recursive descent", "Descida recursiva"), symbol: "arrow.down"),
                NavItem(route: .chapter("ll1"), title: language.pick("Table-driven LL(1)", "LL(1) por tabela"), symbol: "tablecells"),
                NavItem(route: .chapter("pratt"), title: "Pratt", symbol: "chart.bar"),
                NavItem(route: .chapter("lr"), title: language.pick("LR and LALR", "LR e LALR"), symbol: "square.stack.3d.up"),
                NavItem(route: .chapter("peg"), title: language.pick("PEG and packrat", "PEG e packrat"), symbol: "square.grid.2x2"),
                NavItem(route: .chapter("combinadores"), title: language.pick("Combinators", "Combinadores"), symbol: "curlybraces"),
                NavItem(route: .chapter("generalizados"), title: language.pick("Earley and GLR", "Earley e GLR"), symbol: "point.3.connected.trianglepath.dotted"),
            ]
        )
    }

    static func build(for language: AppLanguage) -> NavSection {
        NavSection(
            title: language.pick("Build your parser", "Construa seu parser"),
            color: Color.adaptive(dark: 0x4A9CF5, light: 0x1F5FBF),
            items: [
                NavItem(route: .grammar, title: language.pick("Grammar", "Gramática"), symbol: "pencil.line"),
                NavItem(route: .bench, title: language.pick("Parsing bench", "Bancada de parsing"), symbol: "point.topleft.down.to.point.bottomright.curvepath"),
                NavItem(route: .chapter("producao"), title: language.pick("Errors and recovery", "Erros e recuperação"), symbol: "exclamationmark.triangle"),
            ]
        )
    }

    static func reference(for language: AppLanguage) -> NavSection {
        NavSection(
            title: language.pick("Reference", "Referência"),
            color: Theme.secondary,
            items: [
                NavItem(route: .chapter("comparativo"), title: language.pick("Comparison", "Comparativo"), symbol: "tablecells"),
                NavItem(route: .chapter("mundo-real"), title: language.pick("Who uses what", "Quem usa o quê"), symbol: "magnifyingglass"),
                NavItem(route: .library, title: language.pick("Scanner library", "Biblioteca do Scanner"), symbol: "books.vertical"),
                NavItem(route: .chapter("glossario"), title: language.pick("Glossary", "Glossário"), symbol: "book"),
                NavItem(route: .chapter("fontes"), title: language.pick("Sources & reading", "Fontes e leituras"), symbol: "link"),
            ]
        )
    }

    /// Exercises that practice each chapter's topic.
    static let practice: [String: [String]] = [
        "conceito": ["hora", "calculadora"],
        "gramaticas": ["subtracao", "precedencia", "potencia"],
        "descida-recursiva": ["literais", "binario", "numero", "parenteses", "setas"],
        "ll1": ["comandos"],
        "pratt": ["pratt-nucleo", "pratt-direita", "pratt-tabela", "pratt-led", "pratt-ternario", "shunting", "operadores"],
        "peg": ["setas"],
        "producao": ["listas", "panico"],
        "mundo-real": ["json", "sql", "mini"],
    ]

    static let exercisesColor = TokenPalette.keyword

    static func readingSections(for language: AppLanguage) -> [NavSection] {
        [fundamentals(for: language), techniques(for: language)]
    }

    static func toolSections(for language: AppLanguage) -> [NavSection] {
        [build(for: language), reference(for: language)]
    }

    /// Reading chapters that count toward progress.
    static var chapterCount: Int { chapters(for: .en).count }

    /// Chapters in sidebar order, for "next chapter".
    static func chapters(for language: AppLanguage) -> [NavItem] {
        (readingSections(for: language) + toolSections(for: language)).flatMap(\.items).filter {
            if case .chapter = $0.route { return true } else { return false }
        }
    }

    static func item(for route: Route, language: AppLanguage) -> (section: NavSection, item: NavItem)? {
        for section in readingSections(for: language) + toolSections(for: language) {
            if let item = section.items.first(where: { $0.route == route }) {
                return (section, item)
            }
        }
        return nil
    }
}
