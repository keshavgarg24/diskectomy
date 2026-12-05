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
        case damagedIndex, missing, protected(String)
        public var errorDescription: String? {
            switch self {
            case .damagedIndex: "The recovery list could not be read, so nothing was changed."
            case .missing: "The stored copy is no longer there."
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

    public func hold(_ url: URL, category: String, about: String, bytes: Int64, days: Int, now: Date = Date()) throws {
        lock.lock(); defer { lock.unlock() }
        var items = try load()
        let held = HeldItem(id: UUID(), name: url.lastPathComponent, originalPath: url.path, category: category, about: about,
                            bytes: bytes, removedAt: now, expiresAt: now.addingTimeInterval(Double(days) * 86_400))
        let fm = FileManager.default
        try save(items)   // proves the list is writable before anything moves
        try fm.createDirectory(at: folder(held.id), withIntermediateDirectories: true)
        let stored = folder(held.id).appendingPathComponent(held.name)
        do {
            try fm.moveItem(at: url, to: stored)
        } catch {
            try? fm.removeItem(at: folder(held.id))
            throw error
        }
        items.append(held)
        do { try save(items) }
        catch {
            // An item nobody has a record of could never be restored, so put it straight back.
            try? fm.moveItem(at: stored, to: url)
            throw error
        }
    }

    /// Puts the item back. Never overwrites: if something new is there, the old copy gets another name.
    @discardableResult
    public func restore(_ item: HeldItem, guardWall: PathGuard) throws -> URL {
        lock.lock(); defer { lock.unlock() }
        var items = try load()
        let fm = FileManager.default
        let stored = folder(item.id).appendingPathComponent(item.name)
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
                freed += item.bytes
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
