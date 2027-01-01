import Foundation

public enum NewOxfordAmericanParser {
    public static func parse(_ markup: String) -> DictionaryEntry? {
        guard let entry = MarkupElement.dictionaryEntry(in: markup),
              let headword = entry.attributes["d:title"] else {
            return nil
        }
        return DictionaryEntry(
            headword: headword,
            pronunciation: entry.children(withClass: "hg").first?.americanPronunciation(),
            meanings: entry.descendants(withClass: "se1").compactMap(meaning),
            phrases: entry.children(withClass: "subEntryBlock").flatMap(phrases),
            origin: entry.children(withClass: "etym").first.flatMap(origin)
        )
    }

    private static func meaning(_ section: MarkupElement) -> DictionaryMeaning? {
        let found = definitions(in: section)
        guard !found.isEmpty else { return nil }

        let pronunciation = headerPronunciations(in: section).lazy.compactMap { $0.americanPronunciation() }.first

        return DictionaryMeaning(
            partOfSpeech: section.descendants(withClass: "pos").first?.text() ?? "",
            pronunciation: pronunciation,
            definitions: found
        )
    }

    /// Senses and inflections carry pronunciations of other word forms, so both are skipped.
    private static func headerPronunciations(in element: MarkupElement) -> [MarkupElement] {
        element.elementChildren.flatMap { child -> [MarkupElement] in
            let names = child.classNames
            if names.contains("msDict") || names.contains("se2") || names.contains("infg") { return [] }
            return names.contains("prx") ? [child] : headerPronunciations(in: child)
        }
    }

    private static func definitions(in section: MarkupElement) -> [DictionaryDefinition] {
        section.descendants(withClass: "msDict").compactMap { sense in
            let labels = ["fg", "gg", "lg", "vg"].flatMap { sense.children(withClass: $0) }.map { $0.text() }
            let body = sense.children(withClass: "df").first?.text()
                ?? sense.children(withClass: "xrg").first?.text()
            guard let body = body?.nilIfBlank else { return nil }

            return DictionaryDefinition(
                text: (labels + [body]).joined(separator: " "),
                examples: sense.descendants(withClass: "ex").map { DictionaryExample(text: $0.text()) },
                isSubsense: sense.classNames.contains("t_subsense")
            )
        }
    }

    private static func phrases(_ block: MarkupElement) -> [DictionaryPhrase] {
        // A derivative often has no definition of its own, but is still worth listing.
        let isDerivative = block.classNames.contains("t_derivatives")
        guard isDerivative || block.classNames.contains("t_phrases") || block.classNames.contains("t_phrasalVerbs") else {
            return []
        }
        return block.descendants(withClass: "subEntry").compactMap { subEntry in
            guard let title = subEntry.descendants(withClass: "l").first?.text().nilIfBlank else { return nil }
            let found = definitions(in: subEntry)
            return found.isEmpty && !isDerivative ? nil : DictionaryPhrase(title: title, definitions: found)
        }
    }

    private static func origin(_ section: MarkupElement) -> String? {
        section.text(excluding: "tg_etym").nilIfBlank
    }
}
