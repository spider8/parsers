import ParsersCore
import SwiftUI

/// Os diagramas interativos do guia, escolhidos pelo id que o original dava a cada figura.
struct DemoView: View {
    @Environment(AppModel.self) private var app
    let demo: GuideDemo

    var body: some View {
        FigureCard(title: demo.title ?? Self.name(of: demo, language: app.language), caption: demo.caption?.isEmpty == false ? demo.caption : nil) {
            content.scrollsSideways(below: minWidth)
        }
    }

    /// A largura abaixo da qual o diagrama rola de lado em vez de encolher: a que ele tem na
    /// janela padrão de 1440 pt com a barra lateral e o painel abertos, com folga. Os de painéis lado a
    /// lado ou árvores largas foram desenhados para ela; os outros se ajeitam.
    private var minWidth: CGFloat {
        switch demo.id {
        case "journey", "demo-ll", "demo-lr", "demo-conf", "demo-amb", "demo-deriv", "demo-earley", "demo-inc", "pick-chips": 0
        default: 680
        }
    }

    @ViewBuilder private var content: some View {
        switch demo.id {
        case "demo-rd": RecursiveDescentDemo()
        case "demo-pratt": PrattLab()
        case "pratt-loop": PrattLoopDemo()
        case "journey": JourneyDemo(demo: demo)
        case "demo-cst": CSTDemo()
        case "demo-deriv": DerivationDemo()
        case "demo-amb": AmbiguityDemo()
        case "cls-map": GrammarClassesDemo(demo: demo)
        case "demo-order": BuildOrderDemo()
        case "demo-ll": LL1Demo()
        case "demo-lr": LRDemo()
        case "demo-conf": ConflictDemo()
        case "demo-oc": OrderedChoiceDemo()
        case "demo-peg": PackratDemo()
        case "demo-comb": CombinatorDemo()
        case "demo-earley": EarleyDemo()
        case "demo-err": ErrorRecoveryDemo()
        case "demo-inc": IncrementalEditDemo()
        case "pick-chips": TechniquePickDemo(demo: demo)
        default:
            // Um diagrama novo no guia sem view própria ainda mostra o desenho estático.
            if let svg = demo.svg { SVGFigure(svg: svg) }
        }
    }

    static func name(of demo: GuideDemo, language: AppLanguage) -> String {
        switch demo.id {
        case "journey": language.pick("From stream to tree", "Da fila à árvore")
        case "demo-cst": language.pick("CST and AST", "CST e AST")
        case "demo-deriv": language.pick("Derivations", "Derivações")
        case "demo-amb": language.pick("Ambiguity", "Ambiguidade")
        case "cls-map": language.pick("Grammar classes", "Classes de gramática")
        case "demo-order": language.pick("Construction order", "Ordem de construção")
        case "demo-rd": language.pick("Recursive descent, step by step", "Descida recursiva, passo a passo")
        case "demo-ll": language.pick("Table-driven LL(1)", "LL(1) por tabela")
        case "demo-pratt": language.pick("Binding powers", "Forças de ligação")
        case "demo-lr": language.pick("Shift and reduce", "Empilhar e reduzir")
        case "demo-conf": language.pick("Conflicts", "Conflitos")
        case "demo-oc": language.pick("Ordered choice", "Escolha ordenada")
        case "demo-peg": "Packrat"
        case "demo-comb": language.pick("Combinators", "Combinadores")
        case "demo-earley": "Earley"
        case "demo-err": language.pick("Error recovery", "Recuperação de erros")
        case "demo-inc": language.pick("Incremental editing", "Edição incremental")
        case "pick-chips": language.pick("Which technique fits", "Qual técnica serve")
        case "pratt-loop": language.pick("Follow the loop", "Siga o laço")
        default: demo.id
        }
    }
}
