import XCTest
@testable import MacDictCore

final class QueryNormalizerTests: XCTestCase {
    func testNormalizes() {
        let cases: [(input: String, expected: String?)] = [
            ("  “hello”  \n", "hello"),
            ("state   of   mind", "state of mind"),
            ("mother-in-law", "mother-in-law"),
            ("don't", "don't"),
            ("银行。", "银行"),
            ("…", nil),
            (String(repeating: "a", count: 81), nil)
        ]
        for testCase in cases {
            XCTAssertEqual(QueryNormalizer.normalize(testCase.input), testCase.expected, testCase.input)
        }
    }
}
