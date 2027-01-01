import XCTest
@testable import MacDictCore

final class GestureTrackerTests: XCTestCase {
    private func fingers(_ count: Int, shiftedBy shift: Double = 0) -> [CGPoint] {
        (0..<count).map { CGPoint(x: 0.3 + Double($0) * 0.1 + shift, y: 0.5) }
    }

    func testReportsFingersDurationAndMovementWhenAllLift() throws {
        var tracker = GestureTracker()
        XCTAssertNil(tracker.handle(touches: fingers(2), timestamp: 10.00))
        XCTAssertNil(tracker.handle(touches: fingers(3), timestamp: 10.02))
        XCTAssertNil(tracker.handle(touches: fingers(3, shiftedBy: 0.1), timestamp: 10.08))
        XCTAssertNil(tracker.handle(touches: fingers(1), timestamp: 10.10))
        let gesture = try XCTUnwrap(tracker.handle(touches: [], timestamp: 10.12))

        XCTAssertEqual(gesture.maximumFingers, 3)
        XCTAssertEqual(gesture.seconds, 0.12, accuracy: 0.001)
        XCTAssertEqual(gesture.movement, 0.1, accuracy: 0.001)
    }

    func testStartsAfreshForTheNextGesture() {
        var tracker = GestureTracker()
        _ = tracker.handle(touches: fingers(4), timestamp: 1)
        _ = tracker.handle(touches: [], timestamp: 2)

        XCTAssertNil(tracker.handle(touches: [], timestamp: 3))
        _ = tracker.handle(touches: fingers(3), timestamp: 4)
        XCTAssertEqual(tracker.handle(touches: [], timestamp: 4.5)?.maximumFingers, 3)
    }
}
