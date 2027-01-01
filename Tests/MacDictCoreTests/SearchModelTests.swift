import XCTest
@testable import MacDictCore

@MainActor
final class SearchModelTests: XCTestCase {
    private var recorded: [String] = []

    private func makeModel(found: Bool, unavailable: [AppleDictionary] = []) -> SearchModel {
        SearchModel(
            lookup: { LookupResult(query: $0, plainText: found ? "entry" : nil, unavailable: unavailable) },
            completions: { ["\($0)s"] },
            didFind: { [unowned self] in recorded.append($0) }
        )
    }

    func testFailedLookupShowsTheErrorAndNoSuggestions() async {
        let model = makeModel(found: false)
        await model.submit("blick")?.value
        model.queryDidChange()

        XCTAssertNotNil(model.errorMessage)
        XCTAssertTrue(model.suggestions.isEmpty)
        XCTAssertTrue(recorded.isEmpty)
    }

    func testSuccessfulLookupIsRecorded() async {
        let model = makeModel(found: true)
        await model.submit(" blick ")?.value

        XCTAssertEqual(model.result?.query, "blick")
        XCTAssertEqual(recorded, ["blick"])
    }

    func testTypingOffersSuggestionsAndClearsTheOldResult() async {
        let model = makeModel(found: true)
        await model.submit("blick")?.value
        model.query = "blic"
        model.queryDidChange()

        XCTAssertNil(model.result)
        XCTAssertEqual(model.suggestions, ["blics"])
    }

    func testResetDiscardsALookupStillInFlight() async {
        let model = makeModel(found: false)
        let task = model.submit("blick")
        model.reset()
        await task?.value

        XCTAssertNil(model.errorMessage)
        XCTAssertNil(model.result)
        XCTAssertFalse(model.isLoading)
    }

    func testMessageSetAfterResetSurvivesTheQueryChange() {
        let model = makeModel(found: true)
        model.query = "old"
        model.reset()
        model.errorMessage = "Permission needed."
        model.queryDidChange()

        XCTAssertEqual(model.errorMessage, "Permission needed.")
    }

    func testRejectedQueryReplacesTheEarlierResult() async {
        let model = makeModel(found: true)
        await model.submit("blick")?.value
        model.submit(String(repeating: "a", count: 81))
        model.queryDidChange()

        XCTAssertNil(model.result)
        XCTAssertTrue(model.suggestions.isEmpty)
        XCTAssertNotNil(model.errorMessage)
    }

    func testNamesTheMissingDictionaryWhenNothingIsFound() async {
        let model = makeModel(found: false, unavailable: [.oxfordChinese])
        await model.submit("银行")?.value

        XCTAssertEqual(model.errorMessage?.contains(AppleDictionary.oxfordChinese.displayName), true)
    }
}
