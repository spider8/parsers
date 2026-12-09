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
        if case .welcome = route { return nil }
        return Catalog.item(for: route)?.section.title
    }

    private var title: String {
        if case .welcome = route { return "Boas-vindas" }
        return Catalog.item(for: route)?.item.title ?? ""
    }
}

struct DetailView: View {
    let route: Route

    var body: some View {
        ContentUnavailableView(
            Catalog.item(for: route)?.item.title ?? "Parsers",
            systemImage: "hammer",
            description: Text("Em construção.")
        )
    }
}

struct InspectorView: View {
    let route: Route

    var body: some View {
        ScrollView {
            Text("Texto do capítulo")
                .font(Theme.serif)
                .foregroundStyle(Theme.prose)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
        }
    }
}
