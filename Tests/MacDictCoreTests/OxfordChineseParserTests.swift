import XCTest
@testable import MacDictCore

final class OxfordChineseParserTests: XCTestCase {
    private func entry() throws -> DictionaryEntry {
        try XCTUnwrap(OxfordChineseParser.parse(MarkupSamples.bilingual))
    }

    func testPrefersAmericanPronunciation() throws {
        XCTAssertEqual(try entry().pronunciation, "blɛk")
    }

    func testReadsTranslationAndBilingualExample() throws {
        let meaning = try XCTUnwrap(try entry().meanings.first)
        XCTAssertEqual(meaning.partOfSpeech, "noun")
        XCTAssertEqual(meaning.definitions.map(\.text), ["(object) 小物件 xiǎo wùjiàn"])
        XCTAssertEqual(
            meaning.definitions.first?.examples,
            [DictionaryExample(text: "a red blick", translation: "红色小物件")]
        )
    }

    func testKeepsPhrasalVerbsOutOfTheMainMeanings() throws {
        XCTAssertEqual(try entry().meanings.count, 1)
        XCTAssertEqual(try entry().phrases.map(\.title), ["blick up"])
    }
}
