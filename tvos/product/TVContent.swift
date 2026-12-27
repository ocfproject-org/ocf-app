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

// Source-bound public reading data only. No recording URLs or transcripts.
struct TVCatalogCommand: Decodable, Identifiable {
    let id: String
    let displayCue: String
    let spokenCue: String
    let primary: Bool
    let status: String
    let usage: String
    let explanation: String
    let steps: [String]
}

struct TVCatalogRelated: Decodable, Identifiable {
    let id: String
    let reason: String
}

struct TVCatalogFunction: Decodable, Identifiable {
    let id: String
    let category: String
    let title: String
    let description: String
    let commands: [TVCatalogCommand]
    let tip: String
    let duration: [String]
    let related: [TVCatalogRelated]
}

struct TVCatalogCategory: Decodable, Identifiable {
    let id: String
    let title: String
}

struct TVCatalogPack: Decodable {
    let provisionalText: Bool
    let preparation: String
    let categories: [TVCatalogCategory]
    let functions: [TVCatalogFunction]
}

struct TVCatalog {
    private struct BundlePayload: Decodable {
        let schema: Int
        let source: String
        let sourceHashes: [String: String]
        let locales: [String: TVCatalogPack]
    }
    private static let payload: BundlePayload? = {
        guard let url = Bundle.main.url(forResource: "Catalog", withExtension: "json"),
              let data = try? Data(contentsOf: url), data.count < 8 * 1024 * 1024,
              let result = try? JSONDecoder().decode(BundlePayload.self, from: data), result.schema == 1,
              Set(result.locales.keys) == Set(TVContent.locales.dropFirst()),
              result.source.count == 40, result.sourceHashes.count == 18 else { return nil }
        for pack in result.locales.values {
            let ids = Set(pack.functions.map(\.id))
            let categories = Set(pack.categories.map(\.id))
            guard pack.functions.count == 59, ids.count == 59, categories.count == 12,
                  pack.functions.flatMap(\.commands).count == 73,
                  pack.functions.allSatisfy({categories.contains($0.category) && !$0.title.isEmpty && !$0.commands.isEmpty}) else { return nil }
        }
        return result
    }()

    static func pack(_ locale: String) -> TVCatalogPack? { payload?.locales[locale] }
}
