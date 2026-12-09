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
@Observable
final class Navigator {
    private(set) var route: Route = .welcome
    private var back: [Route] = []
    private var forward: [Route] = []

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
