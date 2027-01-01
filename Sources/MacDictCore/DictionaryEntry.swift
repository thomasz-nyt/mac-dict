public struct DictionaryExample: Equatable, Sendable {
    public let text: String
    public let translation: String?

    public init(text: String, translation: String? = nil) {
        self.text = text
        self.translation = translation
    }
}

public struct DictionaryDefinition: Equatable, Sendable {
    public let text: String
    public let examples: [DictionaryExample]
    public let isSubsense: Bool

    public init(text: String, examples: [DictionaryExample] = [], isSubsense: Bool = false) {
        self.text = text
        self.examples = examples
        self.isSubsense = isSubsense
    }
}

public struct DictionaryMeaning: Equatable, Sendable {
    public let partOfSpeech: String
    public let pronunciation: String?
    public let definitions: [DictionaryDefinition]
}

public struct DictionaryPhrase: Equatable, Sendable {
    public let title: String
    public let definitions: [DictionaryDefinition]
}

public struct DictionaryEntry: Equatable, Sendable {
    public let headword: String
    public let pronunciation: String?
    public let meanings: [DictionaryMeaning]
    public let phrases: [DictionaryPhrase]
    public let origin: String?
}
