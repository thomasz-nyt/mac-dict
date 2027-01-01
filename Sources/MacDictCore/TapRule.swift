public enum TapRule {
    private static let maximumSeconds = 0.30
    private static let maximumMovement = 0.03

    /// Decides whether a finished gesture should look up the word under the pointer.
    ///
    /// Measured on this trackpad:
    /// - deliberate taps: 3 fingers, 0.10–0.19 s, movement 0.001–0.015
    /// - three-finger drags: 0.19–3.30 s, movement 0.093–0.465
    /// - a still three-finger press that was not a tap: 0.66 s, movement 0.007
    public static func isThreeFingerTap(_ gesture: TouchGesture) -> Bool {
        gesture.maximumFingers == 3
            && gesture.seconds <= maximumSeconds
            && gesture.movement <= maximumMovement
    }
}
