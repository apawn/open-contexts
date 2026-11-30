import CoreGraphics

public struct WindowDisplay {
    public let id: UInt32
    public let bounds: CGRect

    public init(id: UInt32, bounds: CGRect) {
        self.id = id
        self.bounds = bounds
    }
}

public enum SidebarDisplay {
    /// Both rectangles must use global Quartz coordinates (origin at the primary display's top left).
    /// A straddling window belongs to exactly one display, with a stable tie break by display ID.
    public static func owner(of frame: CGRect?, displays: [WindowDisplay],
                             previousDisplayID: UInt32? = nil) -> UInt32? {
        if let frame, !frame.isNull, !frame.isInfinite, !frame.isEmpty {
            var bestID: UInt32?
            var bestArea: CGFloat = 0
            for display in displays {
                let intersection = frame.intersection(display.bounds)
                guard !intersection.isNull, !intersection.isEmpty else { continue }
                let area = intersection.width * intersection.height
                if area > bestArea || (area == bestArea && display.id < (bestID ?? .max)) {
                    bestID = display.id
                    bestArea = area
                }
            }
            if let bestID { return bestID }
        }
        // Preserve temporarily unreadable/minimized windows on their last connected display.
        // Unknown geometry remains unassigned until a later scan can resolve it.
        if let previousDisplayID, displays.contains(where: { $0.id == previousDisplayID }) {
            return previousDisplayID
        }
        return displays.count == 1 ? displays.first?.id : nil
    }

    /// Display sections are presentation-only; saved user groups keep their original IDs.
    /// Pass the saved order without grouping processes first: a process on another
    /// display must not pull its local windows ahead of a manually reordered row.
    public static func presentation(groups: [WindowGroup], windowsByGroup: [String: [WindowInfo]],
                                    displayOrder: [UInt32], showUngrouped: Bool) -> SidebarDisplayPresentation {
        let sourceGroups = groups.filter { showUngrouped || $0.id != GroupStore.ungroupedID }
        let current = windowsByGroup.mapValues { $0.filter(\.isOnCurrentSpace) }
        let knownIDs = Set(current.values.flatMap { $0.compactMap(\.displayID) })
        var order: [UInt32] = []
        for id in displayOrder + knownIDs.sorted() where !order.contains(id) { order.append(id) }
        var result = SidebarDisplayPresentation()
        // Unknown display assignments remain accessible in a final section.
        for displayID in order.map(Optional.some) + [nil] {
            for group in sourceGroups {
                let windows = current[group.id, default: []].filter { $0.displayID == displayID }
                guard !windows.isEmpty else { continue }
                let sectionID = "display:\(displayID.map(String.init) ?? "unknown"):\(group.id)"
                result.groups.append(WindowGroup(id: sectionID, name: group.name))
                result.windowsByGroup[sectionID] = SidebarWindowOrder.keepingProcessesTogether(windows)
                result.sourceGroupIDs[sectionID] = group.id
            }
        }
        return result
    }
}

public struct SidebarDisplayPresentation {
    public var groups: [WindowGroup] = []
    public var windowsByGroup: [String: [WindowInfo]] = [:]
    public var sourceGroupIDs: [String: String] = [:]

    public func sourceOrder(from sectionOrder: [String: [String]]) -> [String: [String]] {
        var result: [String: [String]] = [:]
        for group in groups {
            guard let sourceID = sourceGroupIDs[group.id] else { continue }
            result[sourceID, default: []] += sectionOrder[group.id, default: []]
        }
        return result
    }
}
