import Foundation

public struct CollectorItem: Identifiable, Sendable {
    public var id: String { url.path }
    public let url: URL
    public let size: Int64
    public let isDirectory: Bool
    public var assessment: Assessment
    public var name: String { url.lastPathComponent }
    public init(url: URL, size: Int64, isDirectory: Bool, assessment: Assessment) {
        self.url = url; self.size = size; self.isDirectory = isDirectory; self.assessment = assessment
    }
}

/// Items set aside for removal. Nothing happens to them until the user confirms.
public struct Collector: Sendable {
    public private(set) var items: [CollectorItem] = []
    public init() {}

    public var total: Int64 { items.reduce(0) { $0 + $1.size } }
    public var isEmpty: Bool { items.isEmpty }
    public var count: Int { items.count }
    public func contains(_ path: String) -> Bool { items.contains { $0.url.path == path } }

    public enum AddResult: Equatable, Sendable { case added, alreadyIncluded, rejected(String) }

    @discardableResult
    public mutating func add(_ item: CollectorItem) -> AddResult {
        if !item.assessment.removable { return .rejected(item.assessment.headline) }
        let path = item.url.path
        // A folder already covers everything inside it.
        if items.contains(where: { path == $0.url.path || path.hasPrefix($0.url.path + "/") }) { return .alreadyIncluded }
        items.removeAll { $0.url.path.hasPrefix(path + "/") }
        items.append(item)
        return .added
    }

    public mutating func remove(_ path: String) { items.removeAll { $0.url.path == path } }
    public mutating func clear() { items.removeAll() }
}
