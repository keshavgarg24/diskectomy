import CoreServices
import Foundation

/// What one walk of an item found: how big it is, what is in it and when it last changed.
public struct Measure: Hashable, Sendable {
    public var size: Int64 = 0
    public var fileCount = 0
    public var newestChange: Date?
    public var created: Date?
    /// Bytes by kind of file, largest first.
    public var kinds: [(String, Int64)] { byKind.sorted { $0.value > $1.value }.map { ($0.key, $0.value) } }
    public var byKind: [String: Int64] = [:]
    public var largestFiles: [String] = []
    public var unreadableFolders = 0

    public static func of(_ path: String, workers: Int = 4) -> Measure {
        var out = Measure()
        var st = stat()
        guard lstat(path, &st) == 0 else { return out }
        out.created = Date(timeIntervalSince1970: TimeInterval(st.st_birthtimespec.tv_sec))
        let own = Date(timeIntervalSince1970: TimeInterval(st.st_mtimespec.tv_sec))
        switch st.st_mode & S_IFMT {
        case S_IFREG:
            out.size = Int64(st.st_blocks) * 512
            out.fileCount = 1
            out.newestChange = own
            let name = (path as NSString).lastPathComponent
            out.byKind[FileKind.ofFile((name as NSString).pathExtension.lowercased()).rawValue] = out.size
            out.largestFiles = [name]
        case S_IFDIR:
            var options = BulkScanner.Options()
            options.workers = workers
            let root = BulkScanner(options: options).scan(path: path)
            out.size = root.size
            out.fileCount = root.fileCount
            var largest: [(String, Int64)] = []
            root.walk { node in
                if node.inaccessible { out.unreadableFolders += 1 }
                if node.isDirectory { return true }
                if let m = node.modified, m > (out.newestChange ?? .distantPast) { out.newestChange = m }
                let kind = FileKind.ofFile((node.name as NSString).pathExtension.lowercased())
                out.byKind[kind.rawValue, default: 0] += node.size
                if largest.count < 3 || node.size > largest[largest.count - 1].1 {
                    largest.append((node.name, node.size))
                    largest.sort { $0.1 > $1.1 }
                    if largest.count > 3 { largest.removeLast() }
                }
                return true
            }
            if out.newestChange == nil { out.newestChange = own }
            out.largestFiles = largest.map(\.0)
        default: break
        }
        return out
    }
}

/// When macOS last saw a file or app being opened. Spotlight does not record this for most folders.
public enum LastUsed {
    public static func date(_ path: String) -> Date? {
        guard let item = MDItemCreate(nil, path as CFString) else { return nil }
        return MDItemCopyAttribute(item, kMDItemLastUsedDate) as? Date
    }
}

/// An installed app, as far as explaining data needs to know it.
public struct KnownApp: Hashable, Sendable {
    public let name: String
    public let bundleID: String
    public let path: String
    public init(name: String, bundleID: String, path: String) {
        self.name = name; self.bundleID = bundleID; self.path = path
    }
}

/// Measured facts about one item, shown to the user next to the explanation.
public struct ItemFacts: Hashable, Sendable {
    public var measure: Measure
    public var ownerApp: String?
    public var ownerInstalled: Bool?
    public var ownerLastUsed: Date?
    public var lastOpened: Date?

    public static func == (a: ItemFacts, b: ItemFacts) -> Bool { a.measure == b.measure && a.ownerApp == b.ownerApp }
    public func hash(into h: inout Hasher) { h.combine(measure); h.combine(ownerApp) }

    public static func gather(_ url: URL, measure: Measure, ownerHints: [String], env: ScanEnvironment) -> ItemFacts {
        var facts = ItemFacts(measure: measure)
        facts.lastOpened = LastUsed.date(url.path)
        let hints = (ownerHints + [url.lastPathComponent]).map { $0.lowercased() }
        if let app = env.apps.first(where: { app in
            let id = app.bundleID.lowercased(), name = app.name.lowercased()
            return hints.contains { $0 == id || $0.hasPrefix(id + ".") || $0 == name }
        }) {
            facts.ownerApp = app.name
            facts.ownerInstalled = true
            facts.ownerLastUsed = LastUsed.date(app.path)
        } else if let id = hints.first(where: { $0.split(separator: ".").count >= 3 && !$0.contains(" ") }) {
            facts.ownerApp = AppLeftover(bundleID: id, items: []).displayName
            // An empty app list means we never looked, which is not the same as "not installed".
            facts.ownerInstalled = env.apps.isEmpty || id.hasPrefix("com.apple.") ? nil : false
        }
        return facts
    }
}
