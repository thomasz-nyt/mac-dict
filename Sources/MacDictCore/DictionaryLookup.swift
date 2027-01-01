import Foundation

public struct LookupResult: Equatable, Sendable {
    public let query: String
    public let english: [DictionaryEntry]
    public let chinese: [DictionaryEntry]
    public let plainText: String?
    public let unavailable: [AppleDictionary]

    public init(
        query: String,
        english: [DictionaryEntry] = [],
        chinese: [DictionaryEntry] = [],
        plainText: String? = nil,
        unavailable: [AppleDictionary] = []
    ) {
        self.query = query
        self.english = english
        self.chinese = chinese
        self.plainText = plainText
        self.unavailable = unavailable
    }

    public var isEmpty: Bool {
        english.isEmpty && chinese.isEmpty && plainText == nil
    }

    /// Only English is read aloud.
    public var speakableWord: String? {
        query.containsIdeographs ? nil : query
    }

    /// Phrases that are exactly what was asked for, which otherwise sit far below their head verb.
    public var matchedPhrases: [DictionaryPhrase] {
        (english + chinese)
            .flatMap(\.phrases)
            .filter { $0.title.caseInsensitiveCompare(query) == .orderedSame }
    }
}

public actor DictionaryLookup {
    private let source: DictionaryRecordSource

    public init(source: DictionaryRecordSource = SystemDictionarySource()) {
        self.source = source
    }

    public func result(for query: String) -> LookupResult {
        var unavailable: [AppleDictionary] = []

        func entries(_ dictionary: AppleDictionary, parse: (String) -> DictionaryEntry?) -> [DictionaryEntry] {
            guard let markup = source.markup(for: query, in: dictionary) else {
                unavailable.append(dictionary)
                return []
            }
            return markup.compactMap(parse).filter { !$0.meanings.isEmpty || !$0.phrases.isEmpty }
        }

        let english = entries(.newOxfordAmerican, parse: NewOxfordAmericanParser.parse)
        var chinese = entries(.oxfordChinese, parse: OxfordChineseParser.parse)
        // Oxford also matches pinyin, so "run" would otherwise return 闰 and 润.
        if !query.containsIdeographs {
            chinese.removeAll { $0.headword.containsIdeographs }
        }
        let needsFallback = english.isEmpty && chinese.isEmpty

        return LookupResult(
            query: query,
            english: english,
            chinese: chinese,
            plainText: needsFallback ? source.plainText(for: query) : nil,
            unavailable: unavailable
        )
    }
}
