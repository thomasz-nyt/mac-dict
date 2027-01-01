import XCTest
@testable import MacDictCore

private struct StubSource: DictionaryRecordSource {
    var records: [AppleDictionary: [String]] = [:]
    var fallback: String?

    func markup(for term: String, in dictionary: AppleDictionary) -> [String]? { records[dictionary] }
    func plainText(for term: String) -> String? { fallback }
}

final class DictionaryLookupTests: XCTestCase {
    func testReturnsBothDictionaries() async {
        let lookup = DictionaryLookup(source: StubSource(records: [
            .newOxfordAmerican: [MarkupSamples.english],
            .oxfordChinese: [MarkupSamples.bilingual]
        ]))

        let result = await lookup.result(for: "blick")

        XCTAssertEqual(result.english.map(\.headword), ["blick"])
        XCTAssertEqual(result.chinese.map(\.headword), ["blick"])
        XCTAssertNil(result.plainText)
        XCTAssertTrue(result.unavailable.isEmpty)
    }

    func testFallsBackToPlainTextWhenNothingParses() async {
        let lookup = DictionaryLookup(source: StubSource(fallback: "plain entry"))

        let result = await lookup.result(for: "blick")

        XCTAssertEqual(result.plainText, "plain entry")
        XCTAssertEqual(result.unavailable, [.newOxfordAmerican, .oxfordChinese])
        XCTAssertFalse(result.isEmpty)
    }

    func testIsEmptyWhenNoDictionaryHasTheWord() async {
        let lookup = DictionaryLookup(source: StubSource(records: [.newOxfordAmerican: [], .oxfordChinese: []]))

        let result = await lookup.result(for: "blick")

        XCTAssertTrue(result.isEmpty)
    }

    func testPutsTheRequestedPhraseFirst() async {
        let lookup = DictionaryLookup(source: StubSource(records: [.newOxfordAmerican: [MarkupSamples.english]]))

        let result = await lookup.result(for: "Blick up")

        XCTAssertEqual(result.matchedPhrases.map(\.title), ["blick up"])
    }

    func testDropsPinyinMatchesAndEmptyEntriesForAnEnglishQuery() async {
        let lookup = DictionaryLookup(source: StubSource(records: [
            .oxfordChinese: [MarkupSamples.bilingual, MarkupSamples.pinyinMatch, MarkupSamples.empty]
        ]))

        let result = await lookup.result(for: "blick")

        XCTAssertEqual(result.chinese.map(\.headword), ["blick"])
    }

    func testKeepsChineseHeadwordsForAChineseQuery() async {
        let lookup = DictionaryLookup(source: StubSource(records: [.oxfordChinese: [MarkupSamples.pinyinMatch]]))

        let result = await lookup.result(for: "闰")

        XCTAssertEqual(result.chinese.map(\.headword), ["闰"])
    }

    func testOnlyEnglishQueriesAreSpeakable() {
        XCTAssertEqual(LookupResult(query: "blick").speakableWord, "blick")
        XCTAssertNil(LookupResult(query: "银行").speakableWord)
    }
}
