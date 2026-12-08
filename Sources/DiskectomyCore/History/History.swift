import Foundation

public struct HistoryEntry: Codable, Hashable, Identifiable, Sendable {
    public init(name: String, path: String, category: String, bytes: Int64, mode: DeletionMode, status: RemovalStatus,
                message: String?, kept: Int64? = nil) {
        self.name = name; self.path = path; self.category = category; self.bytes = bytes
        self.mode = mode; self.status = status; self.message = message; self.kept = kept
    }

    public var id = UUID()
    public var name: String
    public var path: String
    public var category: String
    public var bytes: Int64
    public var mode: DeletionMode
    public var status: RemovalStatus
    public var message: String?
    /// For items kept in recovery: the space they still use there. Missing in older history, which kept items whole.
    public var kept: Int64?
}

public struct CleanSession: Codable, Hashable, Identifiable, Sendable {
    public var id = UUID()
    public var date: Date
    /// Which screen started it: Clean up, Collector, Large files, Uninstall...
    public var origin: String
    public var entries: [HistoryEntry]
    public var freeBefore: Int64
    public var freeAfter: Int64

    public init(date: Date, origin: String, outcomes: [RemovalOutcome], freeBefore: Int64, freeAfter: Int64) {
        self.date = date; self.origin = origin; self.freeBefore = freeBefore; self.freeAfter = freeAfter
        entries = outcomes.map {
            HistoryEntry(name: $0.request.name, path: $0.request.url.path, category: $0.request.category,
                         bytes: $0.bytes, mode: $0.mode, status: $0.status, message: $0.message, kept: $0.kept)
        }
    }

    /// Space given back to the disk: permanent deletion, plus whatever recovery did not need to keep.
    public var freed: Int64 { entries.reduce(0) { $0 + ($1.mode == .permanent ? $1.bytes : $1.mode == .held ? max(0, $1.bytes - ($1.kept ?? $1.bytes)) : 0) } }
    /// Moved to the Trash: still using space until the Trash is emptied.
    public var trashed: Int64 { entries.reduce(0) { $0 + ($1.mode == .trash ? $1.bytes : 0) } }
    /// Waiting in recovery: still using space until deleted.
    public var held: Int64 { entries.reduce(0) { $0 + ($1.mode == .held ? ($1.kept ?? $1.bytes) : 0) } }
    public var removedCount: Int { entries.filter { $0.status == .removed || $0.status == .partial }.count }
    public var problemCount: Int { entries.count - entries.filter { $0.status == .removed }.count }
}

/// One finished scan, kept to show how storage changes over time.
public struct ScanRecord: Codable, Hashable, Identifiable, Sendable {
    public var id = UUID()
    public var date: Date
    public var target: String
    public var bytes: Int64
    public var files: Int
    public var diskUsed: Int64
    public init(date: Date, target: String, bytes: Int64, files: Int, diskUsed: Int64) {
        self.date = date; self.target = target; self.bytes = bytes; self.files = files; self.diskUsed = diskUsed
    }
}

public struct HistoryData: Codable, Sendable {
    public var sessions: [CleanSession] = []
    public var scans: [ScanRecord] = []
    public init() {}
}

/// A plain JSON file on this Mac. Nothing is ever sent anywhere.
public final class HistoryStore {
    public private(set) var data = HistoryData()
    public private(set) var problem: String?
    public let file: URL

    public static var defaultDirectory: URL {
        URL(fileURLWithPath: NSHomeDirectory() + "/Library/Application Support/Diskectomy")
    }

    public init(directory: URL = HistoryStore.defaultDirectory) {
        file = directory.appendingPathComponent("history.json")
        guard let raw = try? Data(contentsOf: file) else { return }
        do { data = try Self.decoder.decode(HistoryData.self, from: raw) }
        catch {
            // Keep the unreadable file for recovery instead of writing over it.
            let backup = directory.appendingPathComponent("history-unreadable-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: file, to: backup)
            problem = "The history file could not be read. It was saved as \(backup.lastPathComponent)."
        }
    }

    private static var decoder: JSONDecoder { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }

    public func add(_ session: CleanSession) {
        data.sessions.insert(session, at: 0)
        save()
    }

    public func add(_ scan: ScanRecord) {
        data.scans.append(scan)
        if data.scans.count > 200 { data.scans.removeFirst(data.scans.count - 200) }
        save()
    }

    public func clear() { data = HistoryData(); save() }

    public var totalFreed: Int64 { data.sessions.reduce(0) { $0 + $1.freed } }
    public var totalTrashed: Int64 { data.sessions.reduce(0) { $0 + $1.trashed } }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(data).write(to: file, options: .atomic)
            problem = nil
        } catch { problem = "History could not be saved: \(error.localizedDescription)" }
    }

    public func csv() -> String {
        // A leading =, +, - or @ would run as a formula in a spreadsheet, so it is prefixed.
        func q(_ s: String) -> String {
            let safe = s.first.map { "=+-@".contains($0) } == true ? "'" + s : s
            return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        let stamp = ISO8601DateFormatter()
        var rows = ["date,origin,name,category,bytes,action,status,path,note"]
        for session in data.sessions {
            for e in session.entries {
                rows.append([stamp.string(from: session.date), q(session.origin), q(e.name), q(e.category), String(e.bytes),
                             e.mode.rawValue, e.status.rawValue, q(e.path), q(e.message ?? "")].joined(separator: ","))
            }
        }
        return rows.joined(separator: "\n") + "\n"
    }
}
