import SwiftUI

struct ContentView: View {
    @Environment(Navigator.self) private var nav
    @Environment(AppModel.self) private var app
    @AppStorage("showInspector") private var showInspector = true

    var body: some View {
        // As Boas-vindas ocupam a janela toda, como no app de referência: sem painel de leitura
        // e sem barra de navegação sobre a imagem. A preferência do painel não muda por isso.
        let welcome = nav.route == .welcome
        NavigationSplitView {
            Sidebar()
        } detail: {
            DetailView(route: nav.route)
                // As Boas-vindas têm três cartões e a lista de recentes em 660 pt fixos.
                .frame(minWidth: welcome ? 720 : 560, maxWidth: .infinity, maxHeight: .infinity)
        }
        // Aplicado ao split view, e não ao detalhe, o painel vira uma coluna de altura total, com a
        // sua parte da barra de ferramentas por cima, como no app de referência.
        // Nas Boas-vindas o painel some sem que a preferência mude: o SwiftUI devolve `false` ao
        // binding nessa hora, e gravá-lo deixava o painel fechado em todas as outras telas. A
        // rota é lida na hora: quem recebe o `false` é o binding criado antes da troca de tela.
        .inspector(isPresented: Binding(get: { showInspector && !welcome }, set: { if nav.route != .welcome { showInspector = $0 } })) {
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
                    Button { nav.goBack() } label: { Label("Voltar", systemImage: "chevron.left") }
                        .disabled(!nav.canGoBack)
                        .help("Voltar (⌘[)")
                    Button { nav.goForward() } label: { Label("Avançar", systemImage: "chevron.right") }
                        .disabled(!nav.canGoForward)
                        .help("Avançar (⌘])")
                }
                ToolbarItem(placement: .navigation) {
                    Breadcrumb(route: nav.route)
                }
                .sharedBackgroundVisibility(.hidden)
            }
        }
        .confirmationDialog("Zerar o progresso?", isPresented: Bindable(app).confirmingReset) {
            Button("Zerar", role: .destructive) {
                nav.go(.welcome)
                app.resetProgress()
            }
        } message: {
            Text("Apaga o código que você escreveu nos exercícios, os testes passados, as dicas vistas, os capítulos lidos, as telas recentes e o calc.gram editado. Não dá para desfazer.")
        }
        // Sem `.toolbarBackgroundVisibility(.hidden)`: ele também desliga o efeito de borda da
        // rolagem, e o texto passava nítido por baixo do caminho na barra. O painel segue de
        // altura total só por estar no split view.
    }

    private var inspectorToggle: some View {
        Button { showInspector.toggle() } label: {
            Label(showInspector ? "Esconder o painel de leitura" : "Mostrar o painel de leitura", systemImage: "book.pages")
                .symbolVariant(showInspector ? .fill : .none)
                .foregroundStyle(showInspector ? Color.accentColor : .primary)
        }
        .labelStyle(.iconOnly)
        .help(showInspector ? "Esconder o painel de leitura (⌥⌘0)" : "Mostrar o painel de leitura (⌥⌘0)")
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
                Text(position).foregroundStyle(Theme.secondary).monospacedDigit()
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
