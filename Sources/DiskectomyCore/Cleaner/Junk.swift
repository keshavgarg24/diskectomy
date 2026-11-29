import Foundation

public enum DeletionMode: String, Codable, Sendable {
    case trash, permanent
    public var title: String { self == .trash ? "Moved to Trash" : "Deleted" }
}

public struct JunkItem: Identifiable, Hashable, Sendable {
    public var id: String { url.path }
    public let name: String
    public let url: URL
    public let size: Int64
    public let modified: Date?
    public var mode: DeletionMode
    /// Empty the folder but leave the folder itself.
    public var contentsOnly: Bool
    /// Names that identify the owning app, re-checked right before removal.
    public var ownerHints: [String]
    public var assessment: Assessment
    public var selected: Bool

    public init(name: String, url: URL, size: Int64, modified: Date?, mode: DeletionMode, contentsOnly: Bool = false,
                ownerHints: [String] = [], assessment: Assessment) {
        self.name = name; self.url = url; self.size = size; self.modified = modified; self.mode = mode
        self.contentsOnly = contentsOnly; self.ownerHints = ownerHints; self.assessment = assessment
        // Only a clean "safe to remove" is ever selected on the user's behalf.
        self.selected = assessment.verdict == .remove && assessment.removable
    }

    public var selectable: Bool { assessment.removable && assessment.verdict != .keep }
}

public struct JunkCategory: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let symbol: String
    public let explanation: String
    public var items: [JunkItem]

    public init(id: String, name: String, symbol: String, explanation: String, items: [JunkItem]) {
        self.id = id; self.name = name; self.symbol = symbol; self.explanation = explanation; self.items = items
    }
    public var size: Int64 { items.reduce(0) { $0 + $1.size } }
    public var selectedSize: Int64 { items.reduce(0) { $0 + ($1.selected ? $1.size : 0) } }
    public func size(of verdict: Verdict) -> Int64 { items.reduce(0) { $0 + ($1.assessment.verdict == verdict ? $1.size : 0) } }
}

public enum DirectorySize {
    /// Allocated size of a file or folder tree. Symbolic links count as nothing.
    public static func of(_ path: String) -> Int64 {
        var st = stat()
        guard lstat(path, &st) == 0 else { return 0 }
        switch st.st_mode & S_IFMT {
        case S_IFDIR:
            var options = BulkScanner.Options()
            options.workers = 4
            return BulkScanner(options: options).scan(path: path).size
        case S_IFREG: return Int64(st.st_blocks) * 512
        default: return 0
        }
    }

    public static func modified(_ path: String) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
    }
}
