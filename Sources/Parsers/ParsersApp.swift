import ParsersCore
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

        // `-window 1100x680` abre a janela num tamanho, para conferir o mínimo sem arrastar a borda.
        let size = (args.string(forKey: "window") ?? "").split(separator: "x").compactMap { Double($0) }
        if size.count == 2 { LaunchWindow.open(at: NSSize(width: size[0], height: size[1])) }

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
                .environment(\.locale, app.language.locale)
                // Só a altura: a largura mínima sai das três colunas. Um mínimo declarado menor que o do
                // conteúdo faz a janela inteira ser centralizada e cortada dos dois lados.
                .frame(minHeight: 680)
                .onChange(of: navigator.route, initial: true) { _, route in app.progress.visit(route) }
        }
        .defaultSize(width: 1440, height: 900)
        .windowToolbarStyle(.unified(showsTitle: false))
        .commands {
            SidebarCommands()
            CommandGroup(after: .appInfo) {
                Button(app.l("Reset Progress…", "Zerar o progresso…")) { app.confirmingReset = true }
            }
            CommandGroup(after: .sidebar) {
                Button(showInspector
                    ? app.l("Hide Reading Panel", "Esconder o painel de leitura")
                    : app.l("Show Reading Panel", "Mostrar o painel de leitura")
                ) { showInspector.toggle() }
                    .keyboardShortcut("0", modifiers: [.command, .option])
                    .disabled(navigator.route == .welcome)
            }
            CommandMenu(app.l("Navigate", "Navegar")) {
                Button(app.l("Back", "Voltar")) { navigator.goBack() }
                    .keyboardShortcut("[", modifiers: .command)
                    .disabled(!navigator.canGoBack)
                Button(app.l("Forward", "Avançar")) { navigator.goForward() }
                    .keyboardShortcut("]", modifiers: .command)
                    .disabled(!navigator.canGoForward)
                Divider()
                Button(app.l("Welcome", "Boas-vindas")) { navigator.go(.welcome) }
                    .keyboardShortcut("1", modifiers: .command)
                Button(app.l("Grammar", "Gramática")) { navigator.go(.grammar) }
                    .keyboardShortcut("2", modifiers: .command)
                Button(app.l("Parsing Bench", "Bancada de parsing")) { navigator.go(.bench) }
                    .keyboardShortcut("3", modifiers: .command)
                Button(app.l("Scanner Library", "Biblioteca do Scanner")) { navigator.go(.library) }
                    .keyboardShortcut("4", modifiers: .command)
            }
            // Outside an exercise these items are disabled so ⌘↩ passes through to Bench's Parse button.
            CommandMenu(app.l("Exercise", "Exercício")) {
                let session = currentSession
                Group {
                    Button(app.l("Run Tests", "Rodar os testes")) { session?.runTests() }
                        .keyboardShortcut(.return, modifiers: .command)
                    Divider()
                    Button(app.l("Show a Hint", "Mostrar uma dica")) { session?.showNextHint() }
                        .disabled(session.map { $0.hintsShown >= $0.exercise.hints.count } ?? true)
                    Button(app.l("View Solution…", "Ver a solução…")) { session?.requestSolution() }
                    Divider()
                    Button(app.l("Reset to Starter Code", "Recomeçar do código inicial")) { session?.resetToStarter() }
                        .disabled(session.map { $0.code == $0.exercise.starter } ?? true)
                }
                .disabled(session == nil)
            }
            CommandGroup(replacing: .help) {
                let firstChapter = Catalog.chapters(for: app.language)[0]
                Button(app.l("Welcome", "Boas-vindas")) { navigator.go(.welcome) }
                Button(app.l("First Chapter: \(firstChapter.title)", "Primeiro capítulo: \(firstChapter.title)")) { navigator.go(firstChapter.route) }
                Button(app.l("Glossary", "Glossário")) { navigator.go(.chapter("glossario")) }
            }
            CommandMenu(app.l("Language", "Idioma")) {
                Picker(app.l("Language", "Idioma"), selection: Binding(get: { app.language }, set: { app.setLanguage($0) })) {
                    ForEach(AppLanguage.allCases) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
        }
    }

    private var currentSession: ExerciseSession? {
        guard case .exercise(let id) = navigator.route, let exercise = app.book.exercise(id: id) else { return nil }
        return app.session(for: exercise)
    }
}

/// O tamanho pedido por `-window`, aplicado à primeira janela que aparecer.
@MainActor
private enum LaunchWindow {
    private static var pending: NSSize?

    static func open(at size: NSSize) {
        pending = size
        // Na primeira atualização da janela, e não quando ela vira a principal: aberto em segundo
        // plano, o app nunca recebe esse aviso.
        NotificationCenter.default.addObserver(forName: NSWindow.didUpdateNotification, object: nil, queue: .main) { note in
            guard let window = note.object as? NSWindow else { return }
            Task { @MainActor in
                guard let size = pending, window.canBecomeMain else { return }
                pending = nil
                // Nunca abaixo do mínimo que a janela aceita ao arrastar.
                let least = window.contentMinSize
                window.setContentSize(NSSize(width: max(size.width, least.width), height: max(size.height, least.height)))
            }
        }
    }
}
