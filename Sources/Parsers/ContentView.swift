import SwiftUI

struct ContentView: View {
    @Environment(Navigator.self) private var nav
    @State private var showInspector = true

    var body: some View {
        NavigationSplitView {
            Sidebar()
        } detail: {
            DetailView(route: nav.route)
                .frame(minWidth: 560, maxWidth: .infinity, maxHeight: .infinity)
                .inspector(isPresented: $showInspector) {
                    InspectorView(route: nav.route)
                        .inspectorColumnWidth(min: 280, ideal: 340, max: 460)
                }
        }
        .toolbar {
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
            ToolbarItem(placement: .primaryAction) {
                Button { showInspector.toggle() } label: { Image(systemName: "sidebar.right") }
                    .help(showInspector ? "Esconder o texto" : "Mostrar o texto")
                    .keyboardShortcut("0", modifiers: [.command, .option])
            }
        }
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
        }
        .font(.system(size: 12))
        .lineLimit(1)
    }

    private var parent: String? {
        switch route {
        case .welcome: return nil
        case .exercise(let id): return app.book.exercise(id: id).map { "Exercícios › " + app.book.modules[$0.module] }
        default: return Catalog.item(for: route)?.section.title
        }
    }

    private var title: String {
        switch route {
        case .welcome: return "Boas-vindas"
        case .exercise(let id): return app.book.exercise(id: id)?.title ?? ""
        default: return Catalog.item(for: route)?.item.title ?? ""
        }
    }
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
        default:
            placeholder
        }
    }

    private var placeholder: some View {
        ContentUnavailableView(
            Catalog.item(for: route)?.item.title ?? "Parsers",
            systemImage: "hammer",
            description: Text("Em construção.")
        )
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
        default:
            placeholder
        }
    }

    private var placeholder: some View {
        ScrollView {
            Text("Texto do capítulo")
                .font(Theme.serif)
                .foregroundStyle(Theme.prose)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
        }
    }
}
