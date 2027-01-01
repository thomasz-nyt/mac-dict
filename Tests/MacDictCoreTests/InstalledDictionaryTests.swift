import XCTest
@testable import MacDictCore

/// Checks the parsers against the real dictionaries on this Mac, asserting structure only.
final class InstalledDictionaryTests: XCTestCase {
    private func lookUp(_ word: String) async throws -> LookupResult {
        let result = await DictionaryLookup().result(for: word)
        try XCTSkipIf(result.english.isEmpty || result.chinese.isEmpty, "Apple dictionaries are not available")
        return result
    }

    func testCommonWordsParseCleanly() async throws {
        for word in ["holiday", "serendipity", "read", "run"] {
            let result = try await lookUp(word)
            let entry = try XCTUnwrap(result.english.first)
            let definitions = (result.english + result.chinese).flatMap(\.meanings).flatMap(\.definitions)

            XCTAssertEqual(entry.headword, word)
            XCTAssertTrue(entry.meanings.map(\.partOfSpeech).contains { ["noun", "verb"].contains($0) }, word)
            XCTAssertNotNil(entry.pronunciation ?? entry.meanings.compactMap(\.pronunciation).first, word)
            XCTAssertFalse(definitions.contains { $0.text.contains("|") }, word)
        }
    }

    func testReadIsRecognizedAsAVerbWithItsPresentPronunciation() async throws {
        let entry = try await lookUp("read").english.first
        let verb = entry?.meanings.first { $0.partOfSpeech == "verb" }
        XCTAssertEqual(verb?.pronunciation, "rēd")
    }

    func testPastTensePronunciationIsNotShownForTheVerb() async throws {
        for (word, pastTense) in [("run", "ran"), ("give", "ɡāv")] {
            let entry = try await lookUp(word).english.first
            XCTAssertFalse(entry?.meanings.contains { $0.pronunciation == pastTense } ?? true, word)
        }
    }

    func testChineseQueryFindsEnglishTranslations() async throws {
        let result = await DictionaryLookup().result(for: "银行")
        try XCTSkipIf(result.chinese.isEmpty, "Oxford Chinese dictionary is not available")
        XCTAssertTrue(result.chinese.flatMap(\.meanings).flatMap(\.definitions).contains { $0.text.contains("bank") })
    }
}
