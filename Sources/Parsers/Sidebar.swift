import SwiftUI

struct Sidebar: View {
    @Environment(Navigator.self) private var nav

    var body: some View {
        VStack(spacing: 0) {
            List(selection: Binding(get: { nav.route }, set: { if let r = $0 { nav.go(r) } })) {
                NavigationLink(value: Route.welcome) {
                    Label("Boas-vindas", systemImage: "sparkles")
                }

                ForEach(Catalog.readingSections) { section in
                    SidebarSection(section: section)
                }
                ForEach(Catalog.toolSections) { section in
                    SidebarSection(section: section)
                }
            }
            .listStyle(.sidebar)
        }
        .navigationSplitViewColumnWidth(min: 220, ideal: 250, max: 320)
    }
}

private struct SidebarSection: View {
    let section: NavSection

    var body: some View {
        Section(section.title) {
            ForEach(section.items) { item in
                NavigationLink(value: item.route) {
                    Label {
                        Text(item.title)
                    } icon: {
                        Image(systemName: item.symbol).foregroundStyle(section.color)
                    }
                }
            }
        }
    }
}
