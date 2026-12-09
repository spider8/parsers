import SwiftUI

@main
struct ParsersApp: App {
    @State private var navigator = Navigator()

    var body: some Scene {
        WindowGroup("Parsers") {
            ContentView()
                .environment(navigator)
                .preferredColorScheme(.dark)
                .frame(minWidth: 1100, minHeight: 680)
        }
        .defaultSize(width: 1440, height: 900)
        .windowToolbarStyle(.unified(showsTitle: false))
    }
}
