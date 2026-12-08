import Foundation

public struct RemovalRequest: Sendable {
    public var name: String
    public var url: URL
    public var size: Int64
    public var mode: DeletionMode
    public var category: String
    public var contentsOnly: Bool
    public var ownerHints: [String]
    /// Skip, instead of removing, when the owning app is open.
    public var requiresOwnerClosed: Bool
    /// Set for items the user accepted as safe, so they are skipped if that stops being true.
    public var recheck: KnownLocation?
    public var modified: Date?
    public var about = ""
    /// The plain-language name shown to the user.
    public var title: String?

    public init(name: String, url: URL, size: Int64, mode: DeletionMode, category: String,
                contentsOnly: Bool = false, ownerHints: [String] = [], requiresOwnerClosed: Bool = true) {
        self.name = name; self.url = url; self.size = size; self.mode = mode; self.category = category
        self.contentsOnly = contentsOnly; self.ownerHints = ownerHints; self.requiresOwnerClosed = requiresOwnerClosed
    }

    public init(_ item: JunkItem, category: String) {
        self.init(name: item.name, url: item.url, size: item.size, mode: item.mode, category: category,
                  contentsOnly: item.contentsOnly, ownerHints: item.ownerHints)
        recheck = item.assessment.verdict == .remove ? item.known : nil
        modified = item.modified
        title = item.explanation?.title
        about = item.explanation.map { "\($0.title). \($0.whatItIs)" } ?? ""
    }
}

public enum RemovalStatus: String, Codable, Sendable { case removed, partial, skipped, failed }

public struct RemovalOutcome: Sendable {
    public let request: RemovalRequest
    public let mode: DeletionMode
    public let status: RemovalStatus
    public let bytes: Int64
    public let message: String?
    /// For items kept in recovery: the space they still use there (zero when nothing is kept).
    public var kept: Int64? = nil
}

/// The only code in the app that deletes anything.
public struct Remover: Sendable {
    private let env: ScanEnvironment
    private let vault: Vault?
    private let keepDays: Int
    private let policy: VaultPolicy

    /// With a vault and `keepDays` above zero, removed items are held for recovery. Otherwise they are
    /// deleted or trashed at once.
    public init(env: ScanEnvironment, vault: Vault? = nil, keepDays: Int = 0, policy: VaultPolicy = .smart) {
        self.env = env
        self.vault = vault
        self.keepDays = keepDays
        self.policy = policy
    }

    /// Set only for data that rebuilds itself, where recovery can keep nothing and still lose nothing.
    /// The Trash and downloaded mail attachments are never in this set.
    func rebuildNote(_ url: URL) -> String? {
        guard mayDeletePermanently(url) else { return nil }
        let rel = env.relative(PathGuard.canonical(url.deletingLastPathComponent().path) + "/" + url.lastPathComponent).lowercased()
        if rel.hasPrefix(".trash/") || rel.contains("mail downloads") { return nil }
        let comps = Set(rel.split(separator: "/").map(String.init))
        if comps.contains("node_modules") { return "Run your package manager (npm install, pnpm install or yarn) in the project." }
        if comps.contains(".venv") || comps.contains("venv") { return "Recreate it with python -m venv and install the requirements again." }
        if comps.contains("target") { return "Run cargo build in the project." }
        if comps.contains("pods") { return "Run pod install in the project." }
        if comps.contains("deriveddata") { return "Xcode rebuilds it the next time you build." }
        if comps.contains(".build") || comps.contains(".next") || comps.contains(".turbo") { return "Build the project again." }
        return "The app rebuilds it as you use it."
    }

    private static let disposableRoots = [
        "library/caches/", "library/logs/", "library/developer/xcode/deriveddata/",
        "library/developer/coresimulator/caches/", ".cache/", ".npm/_cacache", "library/pnpm/store",
        ".bun/install/cache", ".cargo/registry/cache", ".gradle/caches", ".m2/repository", ".trash/",
        "library/containers/com.apple.mail/data/library/mail downloads/",
    ]
    private static let rebuildableFolders: Set<String> = ["node_modules", "target", ".next", ".turbo", ".venv", "venv", "pods", ".build"]
    private static let embeddedCaches: Set<String> = ["cache", "code cache", "gpucache", "dawncache", "dawnwebgpucache",
        "dawngraphitecache", "shadercache", "grshadercache", "cacheddata", "cachedextensionvsixs", "cachestorage"]

    /// A second wall: permanent deletion is only possible in places made of rebuildable or already-trashed data.
    public func mayDeletePermanently(_ url: URL) -> Bool {
        let rel = env.relative(PathGuard.canonical(url.deletingLastPathComponent().path) + "/" + url.lastPathComponent).lowercased()
        if rel.hasPrefix("/") { return false }
        if Self.disposableRoots.contains(where: { rel.hasPrefix($0) && (rel + "/") != $0 }) { return true }
        let parts = rel.split(separator: "/").map(String.init)
        guard let leaf = parts.last else { return false }
        if rel.hasPrefix("library/containers/"), rel.hasSuffix("/data/library/caches") { return true }
        if rel.hasPrefix("library/application support/"), parts.count >= 4, Self.embeddedCaches.contains(leaf) { return true }
        return parts.count >= 3 && Self.rebuildableFolders.contains(leaf)
    }

    public func remove(_ requests: [RemovalRequest], progress: ((Int, String) -> Void)? = nil) -> [RemovalOutcome] {
        requests.enumerated().map { index, request in
            progress?(index, request.name)
            return remove(request)
        }
    }

    private func remove(_ r: RemovalRequest) -> RemovalOutcome {
        func outcome(_ status: RemovalStatus, _ bytes: Int64, _ mode: DeletionMode, _ message: String? = nil, kept: Int64? = nil) -> RemovalOutcome {
            RemovalOutcome(request: r, mode: mode, status: status, bytes: bytes, message: message, kept: kept)
        }
        if let reason = env.guardWall.blockReason(r.url) { return outcome(.skipped, 0, r.mode, "Protected. \(reason)") }
        if env.isKept(r.url.path) || env.holdsKept(r.url.path) {
            return outcome(.skipped, 0, r.mode, "You chose to always keep this.")
        }
        var st = stat()
        guard lstat(r.url.path, &st) == 0 else { return outcome(.skipped, 0, r.mode, "It is no longer there.") }
        if r.requiresOwnerClosed, let app = env.runningOwner(of: r.ownerHints, in: env.runningApps()) {
            return outcome(.skipped, 0, r.mode, "\(app) is open. Quit it and try again.")
        }
        if r.requiresOwnerClosed, let tool = env.runningTool(for: r.url.path, processes: env.runningProcesses) {
            return outcome(.skipped, 0, r.mode, "\(tool) is running. Let it finish and try again.")
        }
        if let known = r.recheck {
            let now = Advisor(env: env).assess(r.url, known: known, ownerHints: r.ownerHints, modified: r.modified)
            if now.verdict > .remove { return outcome(.skipped, 0, r.mode, "It changed since the check. \(now.headline)") }
        }
        var mode = r.mode
        var note: String?
        if mode == .permanent, !mayDeletePermanently(r.url) {
            mode = .trash
            note = "Moved to the Trash instead of deleting."
        }
        let fm = FileManager.default
        let holder = keepDays > 0 ? vault : nil
        if holder != nil { mode = .held; note = nil }
        func discard(_ url: URL, bytes: Int64) throws -> Int64? {
            if let holder {
                return try holder.hold(url, category: r.category, about: r.about, bytes: bytes, days: keepDays, policy: policy,
                                       rebuildable: rebuildNote(url) != nil, rebuild: rebuildNote(url)).spaceUsed
            }
            if mode == .trash { try fm.trashItem(at: url, resultingItemURL: nil) } else { try fm.removeItem(at: url) }
            return nil
        }
        do {
            guard r.contentsOnly else {
                let kept = try discard(r.url, bytes: r.size)
                return outcome(.removed, r.size, mode, note, kept: kept)
            }
            guard st.st_mode & S_IFMT == S_IFDIR else { return outcome(.skipped, 0, mode, "Expected a folder.") }
            var failures = 0, removed: Int64 = 0, keptTotal: Int64 = 0
            var lastError = ""
            for name in try fm.contentsOfDirectory(atPath: r.url.path) {
                let child = r.url.appendingPathComponent(name)
                let size = DirectorySize.of(child.path)
                do { keptTotal += try discard(child, bytes: size) ?? 0; removed += size } catch { failures += 1; lastError = error.localizedDescription }
            }
            let kept: Int64? = holder == nil ? nil : keptTotal
            if failures == 0 { return outcome(.removed, removed, mode, note, kept: kept) }
            return outcome(removed > 0 ? .partial : .failed, removed, mode, "\(Format.plural(failures, "item")) could not be removed. \(lastError)", kept: kept)
        } catch {
            // A folder can be half deleted before the error, so measure what actually went.
            let gone = max(0, r.size - DirectorySize.of(r.url.path))
            return outcome(mode == .permanent && gone > 0 ? .partial : .failed, mode == .permanent ? gone : 0, mode, error.localizedDescription)
        }
    }
}
