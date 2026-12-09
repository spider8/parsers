import SwiftUI

@main
struct ParsersApp: App {
    @State private var app: AppModel
    @State private var navigator: Navigator

    init() {
        let app = AppModel()
        let args = UserDefaults.standard
        let requested = args.string(forKey: "route").flatMap(Route.init(key:))
        let saved = app.progress.state.lastRoute.flatMap(Route.init(key:))
        _app = State(initialValue: app)
        _navigator = State(initialValue: Navigator(start: requested ?? saved ?? .welcome))
    }

    var body: some Scene {
        WindowGroup("Parsers") {
            ContentView()
                .environment(navigator)
                .environment(app)
                .preferredColorScheme(.dark)
                .frame(minWidth: 1100, minHeight: 680)
                .onChange(of: navigator.route, initial: true) { _, route in app.progress.visit(route) }
        }
        .defaultSize(width: 1440, height: 900)
        .windowToolbarStyle(.unified(showsTitle: false))
    }
}
