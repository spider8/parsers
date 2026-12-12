import Foundation

public enum ResourceLocator {
    /// Root Resources folder: inside the `.app` bundle, or the repository's `Resources/` when
    /// running standalone (`swift test`, `swift run`).
    public static var rootDirectory: URL {
        if let bundled = Bundle.main.resourceURL,
           FileManager.default.fileExists(atPath: bundled.appendingPathComponent("js/guide-engine.js").path) {
            return bundled
        }
        return repositoryResources
    }

    /// Localized content folder (`Resources/en/` or `Resources/pt/`).
    public static func directory(for language: AppLanguage) -> URL {
        rootDirectory.appendingPathComponent(language.rawValue)
    }

    /// Shared JavaScript runtime and guide engine folder (`Resources/js/`).
    public static var jsDirectory: URL {
        rootDirectory.appendingPathComponent("js")
    }

    static var repositoryResources: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ParsersCore
            .deletingLastPathComponent() // Sources
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("Resources")
    }
}
