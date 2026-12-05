import Foundation

/// Judges and explains any single file or folder, and sums up what a check found.
public enum Inspector {
    public static func inspect(_ url: URL, env: ScanEnvironment) -> JunkItem {
        let measure = Measure.of(url.path)
        let hints = [url.lastPathComponent]
        var isDirectory: ObjCBool = false
        _ = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
        let assessment = Advisor(env: env).assess(url, known: nil, modified: measure.newestChange)
        var item = JunkItem(name: url.lastPathComponent, url: url, size: measure.size, modified: measure.newestChange,
                            mode: .trash, ownerHints: hints, assessment: assessment)
        let facts = ItemFacts.gather(url, measure: measure, ownerHints: hints, env: env)
        item.facts = facts
        item.explanation = DataGuide.explain(relativePath: env.relative(url.path), owner: facts.ownerApp,
                                             isDirectory: isDirectory.boolValue, measure: measure)
        item.selected = false
        return item
    }
}

public extension JunkItem {
    /// One honest sentence answering "should I remove this?".
    var advice: String {
        let importance = explanation?.importance ?? .medium
        switch assessment.verdict {
        case .remove:
            return "Yes, you can remove this. It is rebuilt or replaced when needed."
        case .review:
            let lead = importance >= .high ? "Probably not, unless you are sure." : importance == .medium ? "Only after you check it." : "Usually fine, but check the reason first."
            return lead + (explanation.map { " Keep it if: \($0.keepWhen)" } ?? "")
        case .keep:
            return assessment.removable ? "No. Keep this." : "No. This is protected and cannot be removed."
        }
    }
}

public struct Insights: Sendable {
    public var safeBytes: Int64 = 0
    public var reviewBytes: Int64 = 0
    /// Not changed for six months or more.
    public var staleBytes: Int64 = 0
    public var staleCount = 0
    /// Space taken by data of apps that are no longer installed.
    public var orphanBytes: Int64 = 0
    public var byOwner: [(String, Int64)] = []
    public var biggest: [JunkItem] = []

    public init() {}

    public static func build(_ categories: [JunkCategory], now: Date = Date()) -> Insights {
        var out = Insights()
        var owners: [String: Int64] = [:]
        let items = categories.flatMap(\.items)
        for item in items {
            if item.assessment.verdict == .remove { out.safeBytes += item.size }
            if item.assessment.verdict == .review { out.reviewBytes += item.size }
            if let m = item.modified, now.timeIntervalSince(m) > 182 * 86_400 { out.staleBytes += item.size; out.staleCount += 1 }
            if item.facts?.ownerInstalled == false { out.orphanBytes += item.size }
            if let owner = item.facts?.ownerApp { owners[owner, default: 0] += item.size }
        }
        out.byOwner = owners.sorted { $0.value > $1.value }.prefix(8).map { ($0.key, $0.value) }
        out.biggest = Array(items.sorted { $0.size > $1.size }.prefix(6))
        return out
    }
}
