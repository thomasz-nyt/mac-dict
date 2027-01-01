import XCTest
@testable import MacDictCore

final class NewOxfordAmericanParserTests: XCTestCase {
    private func entry() throws -> DictionaryEntry {
        try XCTUnwrap(NewOxfordAmericanParser.parse(MarkupSamples.english))
    }

    func testReadsHeadwordAndPronunciationWithoutSyllableMarks() throws {
        XCTAssertEqual(try entry().headword, "blick")
        XCTAssertEqual(try entry().pronunciation, "blik")
    }

    func testEachPartOfSpeechKeepsItsOwnPronunciationNotTheInflectionOne() throws {
        let meanings = try entry().meanings
        XCTAssertEqual(meanings.map(\.partOfSpeech), ["noun", "verb"])
        XCTAssertNil(meanings[0].pronunciation)
        XCTAssertEqual(meanings[1].pronunciation, "bleek")
    }

    func testReadsSensesSubsensesLabelsAndExamples() throws {
        let definitions = try entry().meanings[0].definitions
        XCTAssertEqual(definitions.map(\.text), ["a small made-up object", "[as modifier] resembling such an object"])
        XCTAssertEqual(definitions.map(\.isSubsense), [false, true])
        XCTAssertEqual(definitions[0].examples.map(\.text), ["the blick sat there", "two blicks"])
    }

    func testReadsPhrasalVerbsAndOrigin() throws {
        XCTAssertEqual(try entry().phrases.map(\.title), ["blick up", "blickness"])
        XCTAssertEqual(try entry().phrases.first?.definitions.map(\.text), ["to tidy in a made-up way"])
        XCTAssertEqual(try entry().origin, "invented for this test.")
    }

    func testNeverTakesAnInflectionPronunciation() throws {
        let entry = try XCTUnwrap(NewOxfordAmericanParser.parse(MarkupSamples.inflectionOnly))
        XCTAssertNil(entry.meanings.first?.pronunciation)
    }

    func testRejectsMalformedMarkup() {
        XCTAssertNil(NewOxfordAmericanParser.parse("<html><body>"))
    }
}
