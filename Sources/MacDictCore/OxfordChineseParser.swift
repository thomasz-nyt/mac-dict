import Foundation

public enum OxfordChineseParser {
    public static func parse(_ markup: String) -> DictionaryEntry? {
        guard let entry = MarkupElement.dictionaryEntry(in: markup),
              let headword = entry.attributes["d:title"] else {
            return nil
        }
        return DictionaryEntry(
            headword: headword,
            pronunciation: entry.children(withClass: "hwg").first?.americanPronunciation(),
            meanings: entry.children(withClass: "gramb").compactMap(meaning),
            phrases: entry.descendants(withClass: "pvsec").compactMap(phrase),
            origin: nil
        )
    }

    private static func meaning(_ group: MarkupElement) -> DictionaryMeaning? {
        let found = definitions(in: group)
        guard !found.isEmpty else { return nil }
        return DictionaryMeaning(
            partOfSpeech: group.descendants(withClass: "ps").first?.text() ?? "",
            pronunciation: nil,
            definitions: found
        )
    }

    private static func definitions(in group: MarkupElement) -> [DictionaryDefinition] {
        group.descendants(withClass: "semb").compactMap { sense in
            let translation = translations(of: sense)
            let examples = sense.descendants(withClass: "exg").compactMap { example -> DictionaryExample? in
                guard let source = example.descendants(withClass: "ex").first?.text().nilIfBlank else { return nil }
                return DictionaryExample(text: source, translation: translations(of: example).nilIfBlank)
            }
            guard !translation.isEmpty || !examples.isEmpty else { return nil }
            return DictionaryDefinition(text: translation, examples: examples)
        }
    }

    private static func translations(of element: MarkupElement) -> String {
        element.elementChildren
            .filter { $0.classNames.contains("trg") || $0.classNames.contains("trgg") }
            .map { $0.text() }
            .joined(separator: "；")
    }

    private static func phrase(_ section: MarkupElement) -> DictionaryPhrase? {
        guard let title = section.descendants(withClass: "pv").first?.text().nilIfBlank else { return nil }
        let found = definitions(in: section)
        return found.isEmpty ? nil : DictionaryPhrase(title: title, definitions: found)
    }
}
