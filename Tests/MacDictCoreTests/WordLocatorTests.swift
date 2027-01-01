import XCTest
@testable import MacDictCore

final class WordLocatorTests: XCTestCase {
    /// One line of text where every character is 10 points wide.
    private func bounds(_ range: NSRange) -> CGRect {
        CGRect(x: range.location * 10, y: 0, width: range.length * 10, height: 20)
    }

    func testFindsTheWordDrawnUnderThePoint() {
        let outcome = WordLocator.word(in: "read the book", at: CGPoint(x: 100, y: 10), bounds: bounds)
        XCTAssertEqual(outcome, .word("book"))
    }

    func testReportsWhenThePointIsNotOnAWord() {
        let outcome = WordLocator.word(in: "read the book", at: CGPoint(x: 100, y: 90), bounds: bounds)
        XCTAssertEqual(outcome, .nothingThere)
    }

    func testReportsUnavailablePositionsForZeroSizedBounds() {
        let outcome = WordLocator.word(in: "read the book", at: .zero) { _ in .zero }
        XCTAssertEqual(outcome, .positionsUnavailable)
    }

    func testReportsUnavailablePositionsWhenEveryWordHasTheSameBounds() {
        let paragraph = CGRect(x: 0, y: 0, width: 800, height: 50)
        let outcome = WordLocator.word(in: "read the book", at: CGPoint(x: 100, y: 10)) { _ in paragraph }
        XCTAssertEqual(outcome, .positionsUnavailable)
    }

    func testFindsTheOnlyWordOfAnElement() {
        let outcome = WordLocator.word(in: "book", at: CGPoint(x: 5, y: 10), bounds: bounds)
        XCTAssertEqual(outcome, .word("book"))
    }

    func testFindsTheWordAtACharacterIndex() {
        XCTAssertEqual(WordLocator.word(in: "read the book", atCharacter: 6), "the")
        XCTAssertNil(WordLocator.word(in: "read the book", atCharacter: 4))
    }
}
