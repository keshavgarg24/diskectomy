import Foundation

/// Capacity numbers for the boot volume, matching what Finder reports.
public struct VolumeInfo: Sendable {
    public var total: Int64 = 0
    public var available: Int64 = 0          // free right now
    public var availableImportant: Int64 = 0 // free after macOS purges purgeable content
    public var name: String = "Macintosh HD"

    public init() {}
    public var used: Int64 { max(0, total - availableImportant) }
    public var purgeable: Int64 { max(0, availableImportant - available) }
    public var usedFraction: Double { total > 0 ? Double(used) / Double(total) : 0 }

    public static func current() -> VolumeInfo {
        var v = VolumeInfo()
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityKey,
                                         .volumeAvailableCapacityForImportantUsageKey, .volumeLocalizedNameKey]
        if let r = try? URL(fileURLWithPath: "/").resourceValues(forKeys: keys) {
            v.total = Int64(r.volumeTotalCapacity ?? 0)
            v.available = Int64(r.volumeAvailableCapacity ?? 0)
            let important = r.volumeAvailableCapacityForImportantUsage ?? 0
            v.availableImportant = important > 0 ? important : v.available
            v.name = r.volumeLocalizedName ?? v.name
        }
        return v
    }
}

/// macOS has no API for asking about Full Disk Access, so we try to open folders it protects.
public enum FullDiskAccess {
    public static func check(home: String = NSHomeDirectory()) -> Bool {
        let probes = [home + "/Library/Safari", home + "/Library/Mail",
                      home + "/Library/Application Support/com.apple.TCC"]
        for probe in probes {
            let fd = open(probe, O_RDONLY | O_DIRECTORY)
            if fd >= 0 { close(fd); return true }
            if errno == EPERM || errno == EACCES { return false }
            // Folder does not exist on this Mac: try the next probe.
        }
        return false
    }
}
