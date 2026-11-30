import CoreGraphics
import XCTest
@testable import OpenContextsCore

final class SidebarDisplayTests: XCTestCase {
    private let displays = [
        WindowDisplay(id: 1, bounds: CGRect(x: 0, y: 0, width: 1440, height: 900)),
        WindowDisplay(id: 2, bounds: CGRect(x: 1440, y: 0, width: 1920, height: 1080))
    ]

    private func window(_ id: String, display: UInt32?, pid: Int32 = 10,
                        current: Bool = true) -> WindowInfo {
        WindowInfo(id: id, appID: "app", appName: "App", title: id, processID: pid,
                   space: WindowSpace(id: current ? 1 : 2, index: 1, isCurrent: current),
                   displayID: display)
    }

    private func sections(_ windows: [WindowInfo]) -> [[String]] {
        let result = SidebarDisplay.presentation(
            groups: [WindowGroup(id: GroupStore.ungroupedID, name: "")],
            windowsByGroup: [GroupStore.ungroupedID: windows], displayOrder: [1, 2], showUngrouped: true)
        return result.groups.map { result.windowsByGroup[$0.id, default: []].map(\.id) }
    }

    func testBothDisplaysRemainAvailableInOneListInFixedOrder() {
        let windows = [window("right", display: 2), window("left", display: 1)]
        XCTAssertEqual(sections(windows), [["left"], ["right"]])
        XCTAssertEqual(sections(windows.reversed()), [["left"], ["right"]])
    }

    func testMovingWindowChangesSectionWithoutLosingOrDuplicatingIt() {
        var item = window("moving", display: 1)
        let before = item
        item.displayID = SidebarDisplay.owner(
            of: CGRect(x: 1600, y: 80, width: 800, height: 600), displays: displays,
            previousDisplayID: item.displayID)
        XCTAssertNotEqual(item, before)
        XCTAssertEqual(item.id, before.id)
        let other = window("left", display: 1)
        XCTAssertEqual(sections([before, other]), [["moving", "left"]])
        XCTAssertEqual(sections([item, other]), [["left"], ["moving"]])
    }

    func testStraddlingWindowUsesLargestAreaAndStableTieBreak() {
        XCTAssertEqual(SidebarDisplay.owner(of: CGRect(x: 1300, y: 0, width: 600, height: 600),
                                             displays: displays), 2)
        let equal = CGRect(x: 1340, y: 0, width: 200, height: 600)
        XCTAssertEqual(SidebarDisplay.owner(of: equal, displays: displays), 1)
        XCTAssertEqual(SidebarDisplay.owner(of: equal, displays: displays.reversed()), 1)
        // Touching an edge is not a positive-area overlap.
        XCTAssertEqual(SidebarDisplay.owner(of: CGRect(x: 1440, y: 0, width: 200, height: 600),
                                             displays: displays), 2)
    }

    func testDisplaysLeftAndAbovePrimaryUseQuartzCoordinates() {
        let layout = displays + [
            WindowDisplay(id: 3, bounds: CGRect(x: -1920, y: 0, width: 1920, height: 1080)),
            WindowDisplay(id: 4, bounds: CGRect(x: 0, y: -1080, width: 1920, height: 1080))
        ]
        XCTAssertEqual(SidebarDisplay.owner(of: CGRect(x: -1800, y: 100, width: 800, height: 600),
                                             displays: layout), 3)
        XCTAssertEqual(SidebarDisplay.owner(of: CGRect(x: 100, y: -900, width: 800, height: 600),
                                             displays: layout), 4)
    }

    func testUnknownGeometryUsesLastConnectedDisplayWithoutDuplicating() {
        XCTAssertEqual(SidebarDisplay.owner(of: nil, displays: displays, previousDisplayID: 2), 2)
        XCTAssertNil(SidebarDisplay.owner(of: nil, displays: displays))
        XCTAssertNil(SidebarDisplay.owner(of: nil, displays: displays, previousDisplayID: 99))
        XCTAssertEqual(sections([window("unknown", display: nil), window("left", display: 1)]),
                       [["left"], ["unknown"]])
    }

    func testDisconnectFallsBackToRemainingDisplayAndReconnectUsesNewGeometry() {
        XCTAssertEqual(SidebarDisplay.owner(of: nil, displays: [displays[0]], previousDisplayID: 2), 1)
        XCTAssertEqual(SidebarDisplay.owner(of: CGRect(x: 1600, y: 80, width: 400, height: 400),
                                             displays: displays, previousDisplayID: 1), 2)
        XCTAssertNil(SidebarDisplay.owner(of: nil, displays: [], previousDisplayID: 1))
    }

    func testSpaceFilteringAndProcessOrderingRemainIntact() {
        let windows = [window("a", display: 1), window("b", display: 1, pid: 20),
                       window("c", display: 1), window("other-screen", display: 2),
                       window("other-space", display: 1, current: false)]
        XCTAssertEqual(sections(windows), [["a", "c", "b"], ["other-screen"]])
        // The keyboard switcher still includes both displays.
        XCTAssertEqual(WindowSwitcher.filter(windows, query: "", allSpaces: false).map(\.window.id),
                       ["a", "b", "c", "other-screen"])
    }

    func testInvalidAndOffscreenFramesRetainLastOwner() {
        for frame in [CGRect.null, .infinite, .zero, CGRect(x: 9000, y: 0, width: 400, height: 400)] {
            XCTAssertEqual(SidebarDisplay.owner(of: frame, displays: displays, previousDisplayID: 2), 2)
            XCTAssertNil(SidebarDisplay.owner(of: frame, displays: displays))
        }
    }
    func testSectionsPreserveUserGroupsAndTranslateDragOrderBack() {
        let groups = [WindowGroup(id: "ungrouped", name: ""), WindowGroup(id: "work", name: "Work")]
        let result = SidebarDisplay.presentation(groups: groups, windowsByGroup: [
            "ungrouped": [window("a", display: 1), window("c", display: 2)],
            "work": [window("b", display: 1), window("d", display: 2)]
        ], displayOrder: [1, 2], showUngrouped: true)
        XCTAssertEqual(result.groups.flatMap { result.windowsByGroup[$0.id, default: []].map(\.id) },
                       ["a", "b", "c", "d"])
        XCTAssertEqual(result.groups.compactMap { result.sourceGroupIDs[$0.id] },
                       ["ungrouped", "work", "ungrouped", "work"])
        XCTAssertEqual(result.sourceOrder(from: result.windowsByGroup.mapValues { $0.map(\.id) }),
                       ["ungrouped": ["a", "c"], "work": ["b", "d"]])
    }

    func testHiddenUngroupedAndEmptyScreensDoNotCreateEmptySections() {
        let result = SidebarDisplay.presentation(
            groups: [WindowGroup(id: "ungrouped", name: ""), WindowGroup(id: "work", name: "Work")],
            windowsByGroup: ["ungrouped": [window("hidden", display: 1)],
                             "work": [window("visible", display: 2)]],
            displayOrder: [1, 2, 3], showUngrouped: false)
        XCTAssertEqual(result.groups.count, 1)
        XCTAssertEqual(result.windowsByGroup.values.flatMap { $0 }.map(\.id), ["visible"])
        XCTAssertEqual(sections([]), [])
    }

    func testDraggingBeforeProcessSharedByBothDisplaysSurvivesRefreshAndRestart() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("groups.json")
        let store = GroupStore(fileURL: fileURL)
        let windows = [window("chat-left", display: 1, pid: 10),
                       window("chat-right", display: 2, pid: 10),
                       window("edge", display: 2, pid: 20),
                       window("edge-other", display: 2, pid: 20)]
        store.reconcile(windows)
        func presentation(_ source: GroupStore) -> SidebarDisplayPresentation {
            SidebarDisplay.presentation(groups: source.groups,
                windowsByGroup: Dictionary(uniqueKeysWithValues: source.groups.map {
                    ($0.id, source.windows(in: $0.id))
                }), displayOrder: [1, 2], showUngrouped: true)
        }
        let before = presentation(store)
        let rightSection = try XCTUnwrap(before.groups.last?.id)
        var preview = before.windowsByGroup.mapValues { $0.map(\.id) }
        preview[rightSection] = ["edge", "chat-right", "edge-other"]
        store.moveWindow(id: "edge", to: GroupStore.ungroupedID, before: "chat-right",
                         visibleOrderByGroup: before.sourceOrder(from: preview))

        func assertOrder(_ source: GroupStore, line: UInt = #line) {
            let result = presentation(source)
            XCTAssertEqual(result.groups.map { result.windowsByGroup[$0.id, default: []].map(\.id) },
                           [["chat-left"], ["edge", "edge-other", "chat-right"]], line: line)
        }
        assertOrder(store)
        store.updateLiveWindows(windows.reversed())
        assertOrder(store)
        let restored = GroupStore(fileURL: fileURL)
        restored.reconcile(windows.reversed())
        assertOrder(restored)
    }

}
