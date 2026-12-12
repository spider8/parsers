import ParsersCore
import SwiftUI

struct Sidebar: View {
    @Environment(Navigator.self) private var nav
    @Environment(AppModel.self) private var app
    @State private var openModules: Set<Int> = [0]

    var body: some View {
        List(selection: Binding(get: { nav.route }, set: { if let r = $0 { nav.go(r) } })) {
            NavigationLink(value: Route.welcome) {
                Label {
                    Text(app.l("Welcome", "Boas-vindas"))
                } icon: {
                    Image(systemName: "sparkles").whiteWhenSelected()
                }
                .whiteWhenSelected()
            }

            ForEach(Catalog.readingSections(for: app.language)) { section in
                SidebarSection(section: section)
            }

            Section(app.l("Exercises", "Exercícios")) {
                ForEach(app.book.modules.indices, id: \.self) { m in
                    DisclosureGroup(isExpanded: moduleBinding(m)) {
                        ForEach(app.book.exercises(inModule: m)) { ex in
                            NavigationLink(value: Route.exercise(ex.id)) {
                                ExerciseRow(exercise: ex, progress: app.progress.progress(ex.id))
                            }
                        }
                    } label: {
                        // O DisclosureGroup só responde na setinha; o título inteiro também abre e fecha.
                        ModuleLabel(index: m, title: app.book.modules[m], exercises: app.book.exercises(inModule: m))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            .onTapGesture { withAnimation { moduleBinding(m).wrappedValue.toggle() } }
                            .accessibilityAddTraits(.isButton)
                    }
                }
            }

            ForEach(Catalog.toolSections(for: app.language)) { section in
                SidebarSection(section: section)
            }
        }
        .listStyle(.sidebar)
        .scrollIndicators(.never)
        .safeAreaBar(edge: .top, spacing: 4) { GrammarHeader() }
        .safeAreaBar(edge: .bottom, spacing: 0) { ProgressFooter(value: app.overallProgress) }
        .scrollEdgeEffectStyle(.hard, for: .vertical)
        .navigationSplitViewColumnWidth(min: 230, ideal: 260, max: 340)
        .onChange(of: nav.route, initial: true) { _, route in
            if case .exercise(let id) = route, let ex = app.book.exercise(id: id) { openModules.insert(ex.module) }
        }
    }

    private func moduleBinding(_ m: Int) -> Binding<Bool> {
        Binding(get: { openModules.contains(m) }, set: { if $0 { openModules.insert(m) } else { openModules.remove(m) } })
    }
}

private struct SidebarSection: View {
    @Environment(AppModel.self) private var app
    let section: NavSection

    var body: some View {
        Section(section.title) {
            ForEach(section.items) { item in
                NavigationLink(value: item.route) {
                    Label {
                        HStack {
                            Text(item.title)
                            Spacer(minLength: 4)
                            if case .chapter(let id) = item.route, app.progress.state.visitedChapters.contains(id) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.white, Theme.readMark)
                                    .help(app.l("Read", "Lido"))
                            }
                        }
                    } icon: {
                        RowIcon(symbol: item.symbol, color: section.color)
                    }
                    .whiteWhenSelected()
                }
            }
        }
    }
}

private struct ModuleLabel: View {
    @Environment(AppModel.self) private var app
    let index: Int
    let title: String
    let exercises: [Exercise]

    var body: some View {
        let solved = exercises.filter { app.progress.progress($0.id).solved }.count
        HStack {
            Text(title)
            Spacer()
            Text("\(solved)/\(exercises.count)")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(solved == exercises.count ? Theme.pass : Theme.secondary)
        }
    }
}

private struct ExerciseRow: View {
    let exercise: Exercise
    let progress: ExerciseProgress

    var body: some View {
        Label {
            Text(exercise.title).lineLimit(1)
        } icon: {
            if progress.solved {
                RowIcon(symbol: "checkmark.circle.fill", color: Theme.pass)
            } else if progress.passed > 0 {
                RowIcon(symbol: "circle.lefthalf.filled", color: Theme.warn)
            } else {
                RowIcon(symbol: "circle", color: Catalog.exercisesColor)
            }
        }
        .whiteWhenSelected()
    }
}

/// Ícone colorido de uma linha. Na linha selecionada fica branco: sobre o azul da seleção as
/// cores de categoria somem, e com "Aumentar contraste" o meio círculo âmbar ficava invisível.
private struct RowIcon: View {
    @Environment(\.backgroundProminence) private var prominence
    let symbol: String
    let color: Color

    var body: some View {
        Image(systemName: symbol)
            .foregroundStyle(prominence == .increased ? AnyShapeStyle(.white) : AnyShapeStyle(color))
    }
}

/// Branco na linha selecionada, e a cor do sistema fora dela. O sistema já faz isso, menos no
/// escuro com "Aumentar contraste", em que deixa texto e ícone num azul-claro apagado sobre
/// o azul da seleção. O ícone de um `Label` não herda o estilo do rótulo: leva o seu.
private struct WhiteWhenSelected: ViewModifier {
    @Environment(\.backgroundProminence) private var prominence

    func body(content: Content) -> some View {
        if prominence == .increased {
            content.foregroundStyle(.white)
        } else {
            content
        }
    }
}

private extension View {
    func whiteWhenSelected() -> some View { modifier(WhiteWhenSelected()) }
}

/// O arquivo da bancada no topo da barra lateral, como o projeto no app de referência.
private struct GrammarHeader: View {
    @Environment(AppModel.self) private var app
    @Environment(Navigator.self) private var nav

    var body: some View {
        Button { nav.go(.grammar) } label: {
            HStack(spacing: 10) {
                Image(systemName: "curlybraces")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(Theme.brand.gradient, in: RoundedRectangle(cornerRadius: 7))
                VStack(alignment: .leading, spacing: 1) {
                    Text(CalcGrammar.fileName).font(.system(size: 13, weight: .semibold))
                    Text(app.grammarSummary).font(.system(size: 11)).foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.tertiary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 10)
        .help(app.l("Open the workbench grammar", "Abrir a gramática da bancada"))
    }
}

private struct ProgressFooter: View {
    @Environment(AppModel.self) private var app
    let value: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Text(app.l("Progress", "Progresso"))
                Spacer()
                Text("\(Int((value * 100).rounded()))%").monospacedDigit()
                Menu {
                    resetButton
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: 18, height: 14)
                        .contentShape(Rectangle())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help(app.l("Progress options", "Opções do progresso"))
                .accessibilityLabel(app.l("Progress options", "Opções do progresso"))
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Theme.secondary)
            ProgressView(value: value)
                .progressViewStyle(.linear)
                .tint(Theme.readMark)
        }
        .contentShape(Rectangle())
        .contextMenu { resetButton }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 14)
    }

    private var resetButton: some View {
        Button(app.l("Reset Progress…", "Zerar o progresso…"), systemImage: "arrow.counterclockwise", role: .destructive) {
            app.confirmingReset = true
        }
    }
}
