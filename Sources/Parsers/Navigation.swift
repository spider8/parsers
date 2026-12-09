import Observation
import SwiftUI

enum Route: Hashable {
    case welcome
    case chapter(String)
    case exercise(String)
    case grammar
    case bench
    case library
}

extension Route {
    /// Forma em texto, para salvar a última tela e abrir uma tela pela linha de comando
    /// (`--route exercise:hora`).
    var key: String {
        switch self {
        case .welcome: "welcome"
        case .chapter(let id): "chapter:" + id
        case .exercise(let id): "exercise:" + id
        case .grammar: "grammar"
        case .bench: "bench"
        case .library: "library"
        }
    }

    init?(key: String) {
        let parts = key.split(separator: ":", maxSplits: 1).map(String.init)
        switch (parts.first, parts.count) {
        case ("welcome", 1): self = .welcome
        case ("grammar", 1): self = .grammar
        case ("bench", 1): self = .bench
        case ("library", 1): self = .library
        case ("chapter", 2): self = .chapter(parts[1])
        case ("exercise", 2): self = .exercise(parts[1])
        default: return nil
        }
    }
}

struct NavItem: Identifiable, Hashable {
    let route: Route
    let title: String
    let symbol: String
    var id: Route { route }
}

struct NavSection: Identifiable {
    let title: String
    let color: Color
    let items: [NavItem]
    var id: String { title }
}

/// Histórico de navegação com voltar e avançar, como no Language Model Builder.
@MainActor
@Observable
final class Navigator {
    private(set) var route: Route
    /// Título dentro do capítulo aberto para onde rolar; quem rola limpa.
    var anchor: String?
    private var back: [Route] = []
    private var forward: [Route] = []

    init(start: Route = .welcome) {
        route = start
    }

    var canGoBack: Bool { !back.isEmpty }
    var canGoForward: Bool { !forward.isEmpty }

    func go(_ next: Route) {
        guard next != route else { return }
        back.append(route)
        forward.removeAll()
        route = next
    }

    func goBack() {
        guard let previous = back.popLast() else { return }
        forward.append(route)
        route = previous
    }

    func goForward() {
        guard let next = forward.popLast() else { return }
        back.append(route)
        route = next
    }
}
