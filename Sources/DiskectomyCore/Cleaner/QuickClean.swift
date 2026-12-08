import Foundation

/// What a cleanup did, in numbers.
public struct CleanSummary: Sendable {
    public var removed = 0
    public var skipped = 0
    public var freed: Int64 = 0
    public var held: Int64 = 0
    public var trashed: Int64 = 0
    public var session: CleanSession?
}

/// Cleaning without a window: the same steps as the Clean up screen and the command line, for Siri and Shortcuts.
/// Only items judged "Safe to remove" are ever included.
public enum QuickClean {
    public static func safeRequests(_ categories: [JunkCategory]) -> [RemovalRequest] {
        categories.flatMap { c in c.items.filter { $0.selected && $0.selectable }.map { RemovalRequest($0, category: c.name) } }
    }

    public static func run(_ requests: [RemovalRequest], env: ScanEnvironment, days: Int = SharedSettings.keepDays,
                           policy: VaultPolicy = SharedSettings.policy, vault: Vault = Vault(),
                           store: HistoryStore = HistoryStore(), origin: String) -> CleanSummary {
        let before = VolumeInfo.current().available
        let started = Date()
        let outcomes = Remover(env: env, vault: days > 0 ? vault : nil, keepDays: days, policy: policy).remove(requests)
        let session = CleanSession(date: started, origin: origin, outcomes: outcomes, freeBefore: before, freeAfter: VolumeInfo.current().available)
        store.add(session)
        return CleanSummary(removed: session.removedCount, skipped: outcomes.filter { $0.status == .skipped || $0.status == .failed }.count,
                            freed: session.freed, held: session.held, trashed: session.trashed, session: session)
    }
}

/// The result of the last check, kept so Siri and Shortcuts can answer without scanning again.
public struct LastCheck: Codable, Sendable {
    public var date: Date
    public var safeBytes: Int64
    public var reviewBytes: Int64
    public var safeItems: Int

    public static var saved: LastCheck? {
        get {
            guard let data = UserDefaults(suiteName: SharedSettings.domain)?.data(forKey: "lastCheck") else { return nil }
            let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
            return try? d.decode(LastCheck.self, from: data)
        }
        set {
            let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601
            UserDefaults(suiteName: SharedSettings.domain)?.set(newValue.flatMap { try? e.encode($0) }, forKey: "lastCheck")
        }
    }

    public init(date: Date = Date(), categories: [JunkCategory]) {
        self.date = date
        let all = categories.flatMap(\.items)
        safeBytes = all.filter { $0.assessment.verdict == .remove }.reduce(0) { $0 + $1.size }
        reviewBytes = all.filter { $0.assessment.verdict == .review }.reduce(0) { $0 + $1.size }
        safeItems = all.filter { $0.assessment.verdict == .remove }.count
    }

    /// A sentence for Siri to read.
    public func spoken(volume: VolumeInfo) -> String {
        let when = date.formatted(.relative(presentation: .named))
        return "\(volume.name) is \(Format.percent(volume.usedFraction)) full with \(Format.bytes(volume.available)) free. "
            + (safeBytes > 0 ? "Diskectomy found \(Format.bytes(safeBytes)) that is safe to remove, checked \(when)."
                             : "At the last check, \(when), nothing was safe to remove.")
    }
}

/// A small file in iCloud Drive that Shortcuts on an iPhone, iPad or Apple Watch can read, to show or speak how full the
/// Mac is. Written only when the user turns it on.
public enum CloudStatus {
    public static var folder: URL {
        URL(fileURLWithPath: NSHomeDirectory() + "/Library/Mobile Documents/com~apple~CloudDocs/Diskectomy")
    }

    @discardableResult
    public static func write(volume: VolumeInfo, check: LastCheck?, to directory: URL = CloudStatus.folder) -> String? {
        var status: [String: Any] = [
            "disk": volume.name, "percentUsed": Int((volume.usedFraction * 100).rounded()), "freeBytes": volume.available,
            "freeText": Format.bytes(volume.available), "totalText": Format.bytes(volume.total),
            "updated": ISO8601DateFormatter().string(from: Date()),
        ]
        if let check {
            status["safeToRemoveBytes"] = check.safeBytes
            status["safeToRemoveText"] = Format.bytes(check.safeBytes)
            status["needsALookText"] = Format.bytes(check.reviewBytes)
            status["summary"] = check.spoken(volume: volume)
        }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try JSONSerialization.data(withJSONObject: status, options: [.prettyPrinted, .sortedKeys])
            try data.write(to: directory.appendingPathComponent("status.json"), options: .atomic)
            return nil
        } catch { return error.localizedDescription }
    }
}
