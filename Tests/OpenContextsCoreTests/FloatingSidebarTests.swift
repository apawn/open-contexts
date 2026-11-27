import CoreGraphics
import XCTest
@testable import OpenContextsCore

final class FloatingSidebarTests: XCTestCase {
    func testProtrudingStickerStaysInsideDisplayAtEveryCorner() {
        let area = CGRect(x: -1440, y: 40, width: 1440, height: 860)
        for point in [CGPoint(x: -2000, y: 2000), CGPoint(x: 1000, y: 2000),
                      CGPoint(x: -2000, y: -1000), CGPoint(x: 1000, y: -1000)] {
            let body = FloatingSidebarLayout.frames(in: FloatingSidebarLayout.bodyArea(in: area),
                width: 188, height: 1000, topLeft: point).expanded
            let sticker = FloatingSidebarLayout.stickerFrame(for: body)
            XCTAssertTrue(area.contains(body.union(sticker)))
            XCTAssertLessThan(sticker.minX, body.minX)
            XCTAssertGreaterThan(sticker.maxY, body.maxY)
        }
    }

    func testOnlyEarMovesWhileFaceBowAndPawsRemainStill() {
        for amount: Float in [-1, 0.65, 1] {
            for row in 0...24 {
                for column in 0...24 {
                    let point = SIMD2<Float>(Float(column) / 24, Float(row) / 24)
                    let result = KittyEarMotion.destination(point, amount: amount)
                    if point.x >= 0.38 || point.y <= 0.58 {
                        XCTAssertEqual(result, point)
                    }
                    XCTAssertEqual(KittyEarMotion.destination(point, amount: 0), point)
                }
            }
            let ear = SIMD2<Float>(0.2, 0.8)
            XCTAssertNotEqual(KittyEarMotion.destination(ear, amount: amount), ear)
        }
    }

    func testRailExpandsRightAndClampsOnDisplaysWithNegativeOrigins() {
        let area = CGRect(x: -1440, y: 40, width: 1440, height: 860)
        for point in [CGPoint(x: -1000, y: 700), CGPoint(x: 500, y: 1200), CGPoint(x: -2000, y: -800)] {
            let frames = FloatingSidebarLayout.frames(in: area, width: 188, height: 420, topLeft: point)
            XCTAssertTrue(area.contains(frames.expanded))
            XCTAssertEqual(frames.edge.minX, frames.expanded.minX)
            XCTAssertEqual(frames.edge.maxY, frames.expanded.maxY)
            XCTAssertEqual(frames.edge.width, 12)
            XCTAssertEqual(frames.expanded.width, 188)
        }
    }

    func testChangingContentHeightKeepsTopAndOversizedContentFits() {
        let area = CGRect(x: 0, y: 40, width: 1000, height: 700)
        let top = CGPoint(x: 300, y: 700)
        let short = FloatingSidebarLayout.frames(in: area, width: 188, height: 140, topLeft: top)
        let tall = FloatingSidebarLayout.frames(in: area, width: 188, height: 500, topLeft: top)
        XCTAssertEqual(short.expanded.maxY, tall.expanded.maxY)
        let oversized = FloatingSidebarLayout.frames(in: area, width: 1600, height: 2000, topLeft: top)
        XCTAssertEqual(oversized.expanded, area)
    }

    func testProcessAdjacencyIsStableAndUsesPIDInsteadOfBundleID() {
        let windows = [("a1", Int32(1)), ("b1", 2), ("a2", 1), ("c1", 3), ("b2", 2)].map {
            WindowInfo(id: $0.0, appID: "same.bundle", appName: "App", title: $0.0, processID: $0.1)
        }
        let ordered = SidebarWindowOrder.keepingProcessesTogether(windows)
        XCTAssertEqual(ordered.map(\.id), ["a1", "a2", "b1", "b2", "c1"])
        XCTAssertEqual(SidebarWindowOrder.keepingProcessesTogether(ordered), ordered)
        XCTAssertEqual(SidebarWindowOrder.keepingProcessesTogether([]), [])
        // Each explicit group is independent, even when it includes the same process.
        XCTAssertEqual(SidebarWindowOrder.keepingProcessesTogether(Array(windows.suffix(2))).map(\.id), ["c1", "b2"])
    }
}
