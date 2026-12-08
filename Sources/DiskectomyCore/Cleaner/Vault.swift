import Foundation

/// One removed item that can still be put back.
public struct HeldItem: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var originalPath: String
    public var category: String
    /// What the data was, in plain words, so it still makes sense weeks later.
    public var about: String
    public var bytes: Int64
    public var removedAt: Date
    public var expiresAt: Date
    /// How the item is kept. Missing in lists written by version 1.1, which always moved items whole.
    public var storage: VaultStorage?
    /// Space the vault really uses for this item.
    public var storedBytes: Int64?
    /// SHA-256 of the archive, checked before anything is restored from it.
    public var sha256: String?
    /// For items that store nothing: what brings the data back.
    public var rebuild: String?

    public var kind: VaultStorage { storage ?? .moved }
    public var spaceUsed: Int64 { storedBytes ?? bytes }
    public var restorable: Bool { kind != .recipe }
}

/// How a removed item is kept for recovery.
public enum VaultStorage: String, Codable, Sendable {
    /// Moved aside whole. Instant, uses the full size.
    case moved
    /// Packed into an Apple Archive. Uses a fraction of the size for text, caches and project files.
    case compressed
    /// Nothing is kept: the data rebuilds itself (caches, build folders, package downloads).
    case recipe

    public var title: String {
        switch self {
        case .moved: "Kept whole"
        case .compressed: "Kept compressed"
        case .recipe: "Rebuilds itself"
        }
    }
}

/// How much effort recovery puts into using less space.
public enum VaultPolicy: String, Codable, CaseIterable, Sendable {
    /// Move whole, never compress. Fastest, uses the most space.
    case fast
    /// Rebuildable data is not kept at all; other items up to 4 GB are compressed.
    case smart
    /// Like smart, and items of any size are compressed.
    case compact

    public var title: String {
        switch self { case .fast: "Fast"; case .smart: "Smart"; case .compact: "Smallest" }
    }
    public var summary: String {
        switch self {
        case .fast: "Items are set aside whole. Quick, but they use their full size."
        case .smart: "Caches and build folders that rebuild themselves take no space. Other items under 4 GB are compressed."
        case .compact: "Like Smart, and larger items are compressed too. Slowest, uses the least space."
        }
    }
    var compressLimit: Int64 { self == .fast ? 0 : self == .smart ? 4 << 30 : .max }
}

/// Keeps removed items on this Mac for a while so they can be restored. Moving within the same disk is
/// instant, but the space is only freed once an item is deleted for good.
///
/// Layout: `<directory>/<id>/<original file name>`, listed in `<directory>/index.json`.
public final class Vault: @unchecked Sendable {
    public static let defaultDays = 30

    public static var defaultDirectory: URL {
        HistoryStore.defaultDirectory.appendingPathComponent("Recovery")
    }

    public enum Failure: LocalizedError {
        case damagedIndex, missing, damaged, recipe, protected(String)
        public var errorDescription: String? {
            switch self {
            case .damagedIndex: "The recovery list could not be read, so nothing was changed."
            case .missing: "The stored copy is no longer there."
            case .damaged: "The stored copy failed its integrity check, so it was not restored. It was left where it is."
            case .recipe: "Nothing was kept for this item because it rebuilds itself."
            case .protected(let why): why
            }
        }
    }

    public let directory: URL
    private let lock = NSLock()
    private var index: URL { directory.appendingPathComponent("index.json") }

    public init(directory: URL = Vault.defaultDirectory) { self.directory = directory }

    /// Newest first. Empty when the list cannot be read.
    public func items() -> [HeldItem] {
        lock.lock(); defer { lock.unlock() }
        return ((try? load()) ?? []).sorted { $0.removedAt > $1.removedAt }
    }

    private func load() throws -> [HeldItem] {
        guard FileManager.default.fileExists(atPath: index.path) else { return [] }
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        do { return try decoder.decode([HeldItem].self, from: Data(contentsOf: index)) }
        catch { throw Failure.damagedIndex }
    }

    private func save(_ items: [HeldItem]) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601; encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(items).write(to: index, options: .atomic)
    }

    private func folder(_ id: UUID) -> URL { directory.appendingPathComponent(id.uuidString) }

    /// Keeps `url` for recovery. With `rebuildable` set (decided by the caller's own safety checks) and a policy other
    /// than `.fast`, nothing is kept at all. Otherwise the item is moved into the vault and, when worthwhile,
    /// compressed there. Any failure after the move leaves the whole item safely in the vault.
    @discardableResult
    public func hold(_ url: URL, category: String, about: String, bytes: Int64, days: Int, policy: VaultPolicy = .smart,
                     rebuildable: Bool = false, rebuild: String? = nil, now: Date = Date()) throws -> HeldItem {
        lock.lock(); defer { lock.unlock() }
        var items = try load()
        var held = HeldItem(id: UUID(), name: url.lastPathComponent, originalPath: url.path, category: category, about: about,
                            bytes: bytes, removedAt: now, expiresAt: now.addingTimeInterval(Double(days) * 86_400))
        let fm = FileManager.default
        try save(items)   // proves the list is writable before anything moves

        if rebuildable, policy != .fast {
            try fm.removeItem(at: url)
            held.storage = .recipe
            held.storedBytes = 0
            held.rebuild = rebuild ?? "It is rebuilt automatically the next time it is needed."
            items.append(held)
            try save(items)
            return held
        }

        try fm.createDirectory(at: folder(held.id), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let stored = folder(held.id).appendingPathComponent(held.name)
        do {
            try fm.moveItem(at: url, to: stored)
        } catch {
            try? fm.removeItem(at: folder(held.id))
            throw error
        }
        held.storage = .moved
        held.storedBytes = bytes
        if policy.compressLimit >= bytes, bytes > 0, let packed = compress(stored, in: folder(held.id), original: bytes) {
            held.storage = .compressed
            held.storedBytes = packed.size
            held.sha256 = packed.hash
        }
        items.append(held)
        do { try save(items) }
        catch {
            // An item nobody has a record of could never be restored, so put it straight back.
            if held.kind == .compressed { if let made = extract(held) { try? fm.moveItem(at: made, to: url) } }
            else { try? fm.moveItem(at: stored, to: url) }
            throw error
        }
        return held
    }

    private static let archiveName = "item.aar"
    private static let alreadySmall: Set<String> = ["jpg", "jpeg", "png", "heic", "gif", "webp", "mp4", "mov", "m4v", "mkv",
        "mp3", "m4a", "aac", "zip", "gz", "tgz", "xz", "bz2", "7z", "rar", "dmg", "pkg", "ipa", "aar", "pdf"]

    /// Packs `stored` into an archive beside it. On success the plain copy is gone and only the archive remains.
    /// Returns nil, leaving the item whole, when packing fails or saves too little to be worth it.
    private func compress(_ stored: URL, in folder: URL, original: Int64) -> (size: Int64, hash: String)? {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: stored.path, isDirectory: &isDir) else { return nil }
        if !isDir.boolValue, Self.alreadySmall.contains(stored.pathExtension.lowercased()) { return nil }
        let archive = folder.appendingPathComponent(Self.archiveName)
        let made = Shell.run("/usr/bin/aa", ["archive", "-d", folder.path, "-include-path", stored.lastPathComponent,
                                              "-o", archive.path, "-a", "lzfse"])
        func abandon() -> (Int64, String)? { try? fm.removeItem(at: archive); return nil }
        guard made.status == 0, let size = (try? fm.attributesOfItem(atPath: archive.path))?[.size] as? Int64, size > 0 else { return abandon() }
        // Not worth the wait to restore if it saves less than a fifth.
        guard Double(size) < Double(original) * 0.8 else { return abandon() }
        guard Shell.run("/usr/bin/aa", ["list", "-i", archive.path]).status == 0,
              let hash = FileHash.sha256(archive.path) else { return abandon() }
        do { try fm.removeItem(at: stored) }
        catch { return abandon() }   // the plain copy may be partly gone; the archive is dropped and what is left stays as it is
        return (size, hash)
    }

    /// Unpacks a compressed item into `directory`, returning the restored URL.
    private func extract(_ item: HeldItem) -> URL? {
        let archive = folder(item.id).appendingPathComponent(Self.archiveName)
        let scratch = folder(item.id).appendingPathComponent("unpacked")
        let fm = FileManager.default
        try? fm.removeItem(at: scratch)
        try? fm.createDirectory(at: scratch, withIntermediateDirectories: true)
        guard Shell.run("/usr/bin/aa", ["extract", "-i", archive.path, "-d", scratch.path]).status == 0 else { return nil }
        let made = scratch.appendingPathComponent(item.name)
        guard (try? fm.attributesOfItem(atPath: made.path)) != nil else { return nil }
        return made
    }

    /// Puts the item back. Never overwrites: if something new is there, the old copy gets another name.
    @discardableResult
    public func restore(_ item: HeldItem, guardWall: PathGuard) throws -> URL {
        lock.lock(); defer { lock.unlock() }
        var items = try load()
        let fm = FileManager.default
        if item.kind == .recipe { throw Failure.recipe }
        var stored = folder(item.id).appendingPathComponent(item.name)
        if item.kind == .compressed {
            let archive = folder(item.id).appendingPathComponent(Self.archiveName)
            guard (try? fm.attributesOfItem(atPath: archive.path)) != nil else { throw Failure.missing }
            if let expected = item.sha256, FileHash.sha256(archive.path) != expected { throw Failure.damaged }
            guard let made = extract(item) else { throw Failure.damaged }
            stored = made
        }
        guard (try? fm.attributesOfItem(atPath: stored.path)) != nil else { throw Failure.missing }
        var target = URL(fileURLWithPath: item.originalPath)
        // The list is a file on disk, so where it says to restore is checked like any other path.
        if let why = guardWall.blockReason(target) { throw Failure.protected(why) }
        let base = target.deletingPathExtension().lastPathComponent, ext = target.pathExtension
        var n = 1
        while (try? fm.attributesOfItem(atPath: target.path)) != nil {
            let name = "\(base) (restored\(n > 1 ? " \(n)" : ""))" + (ext.isEmpty ? "" : "." + ext)
            target = target.deletingLastPathComponent().appendingPathComponent(name)
            n += 1
        }
        try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fm.moveItem(at: stored, to: target)
        try? fm.removeItem(at: folder(item.id))
        items.removeAll { $0.id == item.id }
        try save(items)
        return target
    }

    /// Deletes for good. Returns the bytes freed.
    @discardableResult
    public func purge(_ ids: Set<UUID>) throws -> Int64 {
        lock.lock(); defer { lock.unlock() }
        var items = try load()
        var freed: Int64 = 0
        var firstError: Error?
        for item in items where ids.contains(item.id) {
            do {
                if FileManager.default.fileExists(atPath: folder(item.id).path) { try FileManager.default.removeItem(at: folder(item.id)) }
                freed += item.spaceUsed
                items.removeAll { $0.id == item.id }
            } catch { firstError = firstError ?? error }
        }
        try save(items)
        if let firstError { throw firstError }
        return freed
    }

    @discardableResult
    public func purgeExpired(now: Date = Date()) -> Int64 {
        let old = Set(items().filter { $0.expiresAt <= now }.map(\.id))
        return old.isEmpty ? 0 : ((try? purge(old)) ?? 0)
    }
}
