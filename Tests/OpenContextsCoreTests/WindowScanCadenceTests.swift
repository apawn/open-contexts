import XCTest
@testable import OpenContextsCore

final class WindowScanCadenceTests: XCTestCase {
    func testStableInventoryBacksOffAndRemainsBounded() {
        var cadence = WindowScanCadence()
        XCTAssertEqual(cadence.interval, 0.4)
        for _ in 0..<2 { cadence.completedScan(changed: false) }
        XCTAssertEqual(cadence.interval, 0.4)
        cadence.completedScan(changed: false)
        XCTAssertEqual(cadence.interval, 1.2)
        for _ in 0..<100 { cadence.completedScan(changed: false) }
        XCTAssertEqual(cadence.interval, 1.2)
    }

    func testWindowChangesAndWorkspaceEventsRestoreFastPolling() {
        var cadence = WindowScanCadence()
        for _ in 0..<3 { cadence.completedScan(changed: false) }
        cadence.completedScan(changed: true)
        XCTAssertEqual(cadence.interval, 0.4)
        for _ in 0..<3 { cadence.completedScan(changed: false) }
        cadence.noteActivity()
        XCTAssertEqual(cadence.interval, 0.4)
        cadence.completedScan(changed: false)
        XCTAssertEqual(cadence.interval, 0.4)
    }
}
