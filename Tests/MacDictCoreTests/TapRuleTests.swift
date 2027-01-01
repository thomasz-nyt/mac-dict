import XCTest
@testable import MacDictCore

final class TapRuleTests: XCTestCase {
    func testSeparatesTapsFromOtherGestures() {
        let cases: [(name: String, gesture: TouchGesture, isTap: Bool)] = [
            ("typical tap", TouchGesture(maximumFingers: 3, seconds: 0.11, movement: 0.003), true),
            ("slowest, shakiest tap", TouchGesture(maximumFingers: 3, seconds: 0.19, movement: 0.015), true),
            ("quickest drag", TouchGesture(maximumFingers: 3, seconds: 0.19, movement: 0.187), false),
            ("smallest drag", TouchGesture(maximumFingers: 3, seconds: 0.33, movement: 0.093), false),
            ("still press", TouchGesture(maximumFingers: 3, seconds: 0.66, movement: 0.007), false),
            ("four fingers", TouchGesture(maximumFingers: 4, seconds: 0.12, movement: 0.002), false),
            ("two fingers", TouchGesture(maximumFingers: 2, seconds: 0.10, movement: 0), false)
        ]
        for testCase in cases {
            XCTAssertEqual(TapRule.isThreeFingerTap(testCase.gesture), testCase.isTap, testCase.name)
        }
    }
}
