import CoreGraphics
import Foundation

/// What the fingers did between first touching the trackpad and all lifting.
public struct TouchGesture: Equatable, Sendable {
    public let maximumFingers: Int
    public let seconds: Double
    /// How far the middle of three fingers travelled, as a fraction of the trackpad.
    public let movement: Double

    public init(maximumFingers: Int, seconds: Double, movement: Double) {
        self.maximumFingers = maximumFingers
        self.seconds = seconds
        self.movement = movement
    }
}

public struct GestureTracker {
    private var maximumFingers = 0
    private var began = 0.0
    private var startCentroid: CGPoint?
    private var movement = 0.0

    public init() {}

    /// Feed every trackpad frame. Returns the gesture on the frame where the last finger lifts.
    public mutating func handle(touches: [CGPoint], timestamp: Double) -> TouchGesture? {
        guard !touches.isEmpty else {
            defer { self = GestureTracker() }
            guard maximumFingers > 0 else { return nil }
            return TouchGesture(maximumFingers: maximumFingers, seconds: timestamp - began, movement: movement)
        }
        if maximumFingers == 0 { began = timestamp }
        maximumFingers = max(maximumFingers, touches.count)

        guard touches.count == 3 else { return nil }
        let centroid = CGPoint(
            x: touches.map(\.x).reduce(0, +) / 3,
            y: touches.map(\.y).reduce(0, +) / 3
        )
        guard let start = startCentroid else {
            startCentroid = centroid
            return nil
        }
        movement = max(movement, hypot(centroid.x - start.x, centroid.y - start.y))
        return nil
    }
}
