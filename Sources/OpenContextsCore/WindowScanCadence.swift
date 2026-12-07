/// Keep changes responsive, then back off while the window inventory is stable.
public struct WindowScanCadence {
    private var quietScans = 0
    public var interval: Double { quietScans >= 3 ? 1.2 : 0.4 }

    public init() {}

    public mutating func noteActivity() { quietScans = 0 }

    public mutating func completedScan(changed: Bool) {
        quietScans = changed ? 0 : min(3, quietScans + 1)
    }
}
