import SwiftUI

@main
struct ParsersApp: App {
    @State private var app: AppModel
    @State private var navigator: Navigator
    @AppStorage("showInspector") private var showInspector = true

    init() {
        let args = UserDefaults.standard
        // Sem a restauração de janelas do AppKit: o app já reabre na última tela (`lastRoute`) e
        // o tamanho da janela é salvo à parte. Com ela, um estado salvo por uma versão anterior
        // (ou deixado por um encerramento forçado) "restaura" uma janela que o SwiftUI não
        // reconhece, e o app abre sem janela nenhuma.
        args.register(defaults: ["ApplePersistenceIgnoreState": true])
        // `-appearance light`, `dark`, `light-hc` ou `dark-hc` na linha de comando, para conferir
        // as telas em cada aparência sem mexer nos Ajustes do Sistema. Sem ele, segue o sistema.
        let names: [String: NSAppearance.Name] = [
            "light": .aqua, "dark": .darkAqua,
            "light-hc": .accessibilityHighContrastAqua, "dark-hc": .accessibilityHighContrastDarkAqua,
        ]
        if let key = args.string(forKey: "appearance"), let name = names[key] {
            NSApplication.shared.appearance = NSAppearance(named: name)
        }

        let app = AppModel()
        let requested = args.string(forKey: "route").flatMap(Route.init(key:))
        let saved = app.progress.state.lastRoute.flatMap(Route.init(key:))
        _app = State(initialValue: app)
        let navigator = Navigator(start: requested ?? saved ?? .welcome)
        // `-anchor demo-lr` (um diagrama) ou `-anchor conflitos` (uma seção) rola o capítulo ou a
        // biblioteca aberta por `-route` até lá.
        navigator.anchor = args.string(forKey: "anchor")
        _navigator = State(initialValue: navigator)
    }

    var body: some Scene {
        // Com id fixo, a janela salva continua reconhecível depois de uma atualização. Sem ele o
        // identificador sai do tipo da view, muda a cada modificador novo, e o macOS "restaura"
        // uma janela que não existe: o app abre sem janela nenhuma.
        WindowGroup("Parsers", id: "main") {
            ContentView()
                .environment(navigator)
                .environment(app)
                .frame(minWidth: 1100, minHeight: 680)
                .onChange(of: navigator.route, initial: true) { _, route in app.progress.visit(route) }
        }
        .defaultSize(width: 1440, height: 900)
        .windowToolbarStyle(.unified(showsTitle: false))
        .commands {
            SidebarCommands()
            CommandGroup(after: .sidebar) {
                Button(showInspector ? "Esconder o painel de leitura" : "Mostrar o painel de leitura") { showInspector.toggle() }
                    .keyboardShortcut("0", modifiers: [.command, .option])
                    .disabled(navigator.route == .welcome)
            }
            CommandMenu("Navegar") {
                Button("Voltar") { navigator.goBack() }
                    .keyboardShortcut("[", modifiers: .command)
                    .disabled(!navigator.canGoBack)
                Button("Avançar") { navigator.goForward() }
                    .keyboardShortcut("]", modifiers: .command)
                    .disabled(!navigator.canGoForward)
                Divider()
                Button("Boas-vindas") { navigator.go(.welcome) }
                    .keyboardShortcut("1", modifiers: .command)
                Button("Gramática") { navigator.go(.grammar) }
                    .keyboardShortcut("2", modifiers: .command)
                Button("Bancada de parsing") { navigator.go(.bench) }
                    .keyboardShortcut("3", modifiers: .command)
                Button("Biblioteca do Scanner") { navigator.go(.library) }
                    .keyboardShortcut("4", modifiers: .command)
            }
            // Fora de um exercício os itens ficam desligados, e item desligado deixa o atalho
            // passar: ⌘↩ na Bancada continua sendo o Analisar.
            CommandMenu("Exercício") {
                let session = currentSession
                Group {
                    Button("Rodar os testes") { session?.runTests() }
                        .keyboardShortcut(.return, modifiers: .command)
                    Divider()
                    Button("Mostrar uma dica") { session?.showNextHint() }
                        .disabled(session.map { $0.hintsShown >= $0.exercise.hints.count } ?? true)
                    Button("Ver a solução…") { session?.requestSolution() }
                    Divider()
                    Button("Recomeçar do código inicial") { session?.resetToStarter() }
                        .disabled(session.map { $0.code == $0.exercise.starter } ?? true)
                }
                .disabled(session == nil)
            }
            CommandGroup(replacing: .help) {
                Button("Boas-vindas") { navigator.go(.welcome) }
                Button("Primeiro capítulo: \(Catalog.chapters[0].title)") { navigator.go(Catalog.chapters[0].route) }
                Button("Glossário") { navigator.go(.chapter("glossario")) }
            }
        }
    }

    private var currentSession: ExerciseSession? {
        guard case .exercise(let id) = navigator.route, let exercise = app.book.exercise(id: id) else { return nil }
        return app.session(for: exercise)
    }
}
