import Foundation

/// Idioma da interface e do conteúdo. Segue o primeiro idioma preferido do macOS até o usuário
/// escolher um no menu Idioma; `-lang en|pt` força um idioma só naquela execução.
public enum AppLanguage: String, CaseIterable, Codable, Sendable, Identifiable {
    case en
    case pt

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .en: "English"
        case .pt: "Português (Brasil)"
        }
    }

    public var locale: Locale {
        switch self {
        case .en: Locale(identifier: "en_US")
        case .pt: Locale(identifier: "pt_BR")
        }
    }

    /// Chave do UserDefaults com a escolha do usuário (`en` ou `pt`).
    public static let storageKey = "appLanguage"

    /// O idioma desta execução: `-lang`, depois a escolha salva, depois o sistema.
    public static var current: AppLanguage {
        let defaults = UserDefaults.standard
        return resolve(
            argument: defaults.string(forKey: "lang"),
            saved: defaults.string(forKey: storageKey),
            preferred: Locale.preferredLanguages
        )
    }

    /// Português de qualquer região como primeiro idioma preferido dá português; qualquer outro, inglês.
    public static func resolve(argument: String?, saved: String?, preferred: [String]) -> AppLanguage {
        if let argument, let forced = AppLanguage(rawValue: argument.lowercased()) { return forced }
        if let saved, let chosen = AppLanguage(rawValue: saved.lowercased()) { return chosen }
        let first = preferred.first?.lowercased() ?? ""
        return first == "pt" || first.hasPrefix("pt-") || first.hasPrefix("pt_") ? .pt : .en
    }

    public func pick(_ en: String, _ pt: String) -> String {
        self == .en ? en : pt
    }
}
