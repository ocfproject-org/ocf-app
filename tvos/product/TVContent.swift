// SPDX-License-Identifier: Apache-2.0
import Foundation

struct TVGuideSection: Decodable, Identifiable {
    let id: String
    let title: String
    let text: String
}

struct TVContent {
    static let locales = ["auto", "en-US", "es", "pt-BR", "fr", "zh-Hans"]
    static let languageNames = ["en-US": "English (US)", "es": "Español",
                                "pt-BR": "Português (Brasil)", "fr": "Français", "zh-Hans": "简体中文"]
    private static let copy = load([String: [String: String]].self, "Copy") ?? [:]
    private static let guides = load([String: [TVGuideSection]].self, "Guide") ?? [:]

    static func language(_ preference: String) -> String {
        if languageNames[preference] != nil { return preference }
        for language in Locale.preferredLanguages {
            let code = language.lowercased()
            if code.hasPrefix("en") { return "en-US" }
            if code.hasPrefix("es") { return "es" }
            if code.hasPrefix("pt") { return "pt-BR" }
            if code.hasPrefix("fr") { return "fr" }
            if code.hasPrefix("zh-hans") || code == "zh-cn" || code == "zh-sg" { return "zh-Hans" }
        }
        return "en-US"
    }

    let locale: String
    subscript(_ key: String) -> String { Self.copy[locale]?[key] ?? Self.copy["en-US"]?[key] ?? key }
    var guide: [TVGuideSection] { Self.guides[locale] ?? [] }
    var complete: Bool { !(Self.copy[locale] ?? [:]).isEmpty && guide.count == 3 }

    private static func load<T: Decodable>(_ type: T.Type, _ name: String) -> T? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
