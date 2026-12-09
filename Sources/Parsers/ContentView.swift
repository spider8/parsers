import SwiftUI

struct ContentView: View {
    @Environment(Navigator.self) private var nav
    @AppStorage("showInspector") private var showInspector = true

    var body: some View {
        // As Boas-vindas ocupam a janela toda, como no app de referência: sem painel de leitura
        // e sem barra de navegação sobre a imagem. A preferência do painel não muda por isso.
        let welcome = nav.route == .welcome
        NavigationSplitView {
            Sidebar()
        } detail: {
            DetailView(route: nav.route)
                .frame(minWidth: 560, maxWidth: .infinity, maxHeight: .infinity)
        }
        // Aplicado ao split view, e não ao detalhe, o painel vira uma coluna de altura total, com a
        // sua parte da barra de ferramentas por cima, como no app de referência.
        .inspector(isPresented: Binding(get: { showInspector && !welcome }, set: { showInspector = $0 })) {
            InspectorView(route: nav.route)
                .inspectorColumnWidth(min: 280, ideal: 340, max: 460)
                .background { BehindWindowMaterial().ignoresSafeArea() }
                .toolbar {
                    if !welcome {
                        ToolbarSpacer(.flexible)
                        ToolbarItem(placement: .primaryAction) { inspectorToggle }
                    }
                }
        }
        .toolbar {
            if !welcome {
                ToolbarItemGroup(placement: .navigation) {
                    Button { nav.goBack() } label: { Image(systemName: "chevron.left") }
                        .disabled(!nav.canGoBack)
                        .help("Voltar")
                        .keyboardShortcut("[", modifiers: .command)
                    Button { nav.goForward() } label: { Image(systemName: "chevron.right") }
                        .disabled(!nav.canGoForward)
                        .help("Avançar")
                        .keyboardShortcut("]", modifiers: .command)
                }
                ToolbarItem(placement: .navigation) {
                    Breadcrumb(route: nav.route)
                }
                .sharedBackgroundVisibility(.hidden)
            }
        }
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
    }

    private var inspectorToggle: some View {
        Button { showInspector.toggle() } label: {
            Image(systemName: "book.pages")
                .symbolVariant(showInspector ? .fill : .none)
                .foregroundStyle(showInspector ? Color.accentColor : .primary)
        }
            .help(showInspector ? "Esconder o texto" : "Mostrar o texto")
            .keyboardShortcut("0", modifiers: [.command, .option])
    }
}

private struct Breadcrumb: View {
    @Environment(AppModel.self) private var app
    let route: Route

    var body: some View {
        HStack(spacing: 6) {
            if let parent {
                Text(parent).foregroundStyle(Theme.secondary)
                Image(systemName: "chevron.compact.right").foregroundStyle(Theme.tertiary)
            }
            Text(title).fontWeight(.semibold)
            if let position {
                Text(position).foregroundStyle(Theme.tertiary).monospacedDigit()
            }
        }
        .font(.system(size: 13))
        .lineLimit(1)
        .padding(.horizontal, 6)
    }

    /// "7 de 15": onde a página está na trilha de capítulos ou de exercícios.
    private var position: String? {
        switch route {
        case .chapter:
            let chapters = Catalog.chapters
            return chapters.firstIndex { $0.route == route }.map { "\($0 + 1) de \(chapters.count)" }
        case .exercise(let id):
            let all = app.book.exercises
            return all.firstIndex { $0.id == id }.map { "\($0 + 1) de \(all.count)" }
        default:
            return nil
        }
    }

    private var parent: String? { app.section(of: route) }
    private var title: String { app.title(of: route) }
}

struct DetailView: View {
    @Environment(AppModel.self) private var app
    let route: Route

    var body: some View {
        switch route {
        case .exercise(let id):
            if let ex = app.book.exercise(id: id) {
                ExerciseView(session: app.session(for: ex)).id(id)
            }
        case .chapter(let id):
            if let chapter = app.guide.chapter(id: id) {
                ChapterView(chapter: chapter).id(id)
            }
        case .bench:
            BenchView()
        case .library:
            LibraryView()
        case .grammar:
            GrammarView()
        case .welcome:
            WelcomeView()
        }
    }
}

struct InspectorView: View {
    @Environment(AppModel.self) private var app
    let route: Route

    var body: some View {
        switch route {
        case .exercise(let id):
            if let ex = app.book.exercise(id: id) { ExerciseInspector(session: app.session(for: ex)).id(id) }
        case .chapter(let id):
            if let chapter = app.guide.chapter(id: id) { ChapterInspector(chapter: chapter).id(id) }
        case .bench:
            BenchInspector()
        case .library:
            LibraryInspector()
        case .grammar:
            GrammarInspector()
        case .welcome:
            WelcomeInspector()
        }
    }
}
