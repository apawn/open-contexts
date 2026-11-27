/// Preserves the first occurrence of each process and the relative order of its windows.
/// Apply separately to each user group so explicit group membership is preserved.
public enum SidebarWindowOrder {
    public static func keepingProcessesTogether(_ windows: [WindowInfo]) -> [WindowInfo] {
        var processes: [Int32] = []
        var buckets: [Int32: [WindowInfo]] = [:]
        for window in windows {
            if buckets[window.processID] == nil { processes.append(window.processID) }
            buckets[window.processID, default: []].append(window)
        }
        return processes.flatMap { buckets[$0, default: []] }
    }
}
