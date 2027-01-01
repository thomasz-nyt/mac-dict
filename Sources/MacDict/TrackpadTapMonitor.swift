import AppKit
import MacDictCore

/// Reads raw touches through the private MultitouchSupport framework, because macOS offers no
/// public way to observe a three-finger tap in other apps. See docs/adr/0002.
final class TrackpadTapMonitor {
    private typealias FrameCallback =
        @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32
    private typealias CreateList = @convention(c) () -> Unmanaged<CFArray>?
    private typealias Register = @convention(c) (UnsafeMutableRawPointer, FrameCallback) -> Void
    private typealias Start = @convention(c) (UnsafeMutableRawPointer, Int32) -> Void
    private typealias Stop = @convention(c) (UnsafeMutableRawPointer) -> Void

    // Layout of one touch record in the private framework.
    private static let touchStride = 96
    private static let stateOffset = 20
    private static let xOffset = 32
    private static let yOffset = 36
    private static let touchingStates: Set<Int32> = [3, 4]

    // The C callback cannot capture anything, so it reports to the single running monitor.
    private static var current: TrackpadTapMonitor?

    private static let framework = dlopen(
        "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport",
        RTLD_NOW
    )

    private let onTap: () -> Void
    // One per device, so that a mouse resting under a finger cannot end a trackpad gesture.
    private var trackers: [UnsafeMutableRawPointer: GestureTracker] = [:]
    private var devices: CFArray?

    init(onTap: @escaping () -> Void) {
        self.onTap = onTap
    }

    /// Returns false when no trackpad can be observed.
    @discardableResult
    func start() -> Bool {
        stop()
        guard let createList = Self.symbol("MTDeviceCreateList", as: CreateList.self),
              let register = Self.symbol("MTRegisterContactFrameCallback", as: Register.self),
              let startDevice = Self.symbol("MTDeviceStart", as: Start.self),
              let list = createList()?.takeRetainedValue(),
              CFArrayGetCount(list) > 0 else {
            return false
        }
        Self.current = self
        devices = list
        for device in Self.pointers(in: list) {
            register(device, Self.callback)
            startDevice(device, 0)
        }
        return true
    }

    func stop() {
        guard let devices,
              let unregister = Self.symbol("MTUnregisterContactFrameCallback", as: Register.self),
              let stopDevice = Self.symbol("MTDeviceStop", as: Stop.self) else {
            return
        }
        for device in Self.pointers(in: devices) {
            unregister(device, Self.callback)
            stopDevice(device)
        }
        self.devices = nil
        trackers = [:]
    }

    private func handle(touches: [CGPoint], timestamp: Double, device: UnsafeMutableRawPointer) {
        guard let gesture = trackers[device, default: GestureTracker()].handle(touches: touches, timestamp: timestamp),
              TapRule.isThreeFingerTap(gesture) else {
            return
        }
        onTap()
    }

    private static let callback: FrameCallback = { device, records, count, timestamp, _ in
        guard let device else { return 0 }
        var touches: [CGPoint] = []
        if let records {
            for index in 0..<Int(count) {
                let record = records + index * TrackpadTapMonitor.touchStride
                let state = record.load(fromByteOffset: TrackpadTapMonitor.stateOffset, as: Int32.self)
                guard TrackpadTapMonitor.touchingStates.contains(state) else { continue }
                touches.append(CGPoint(
                    x: Double(record.load(fromByteOffset: TrackpadTapMonitor.xOffset, as: Float.self)),
                    y: Double(record.load(fromByteOffset: TrackpadTapMonitor.yOffset, as: Float.self))
                ))
            }
        }
        DispatchQueue.main.async {
            TrackpadTapMonitor.current?.handle(touches: touches, timestamp: timestamp, device: device)
        }
        return 0
    }

    private static func pointers(in list: CFArray) -> [UnsafeMutableRawPointer] {
        (0..<CFArrayGetCount(list)).compactMap {
            UnsafeMutableRawPointer(mutating: CFArrayGetValueAtIndex(list, $0))
        }
    }

    private static func symbol<T>(_ name: String, as type: T.Type) -> T? {
        guard let pointer = dlsym(framework, name) else { return nil }
        return unsafeBitCast(pointer, to: T.self)
    }
}
