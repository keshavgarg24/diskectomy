import Foundation

public enum FileKind: String, CaseIterable, Sendable {
    case developer = "Developer files", caches = "Caches and logs", apps = "Apps", video = "Video", photos = "Photos",
         audio = "Audio", documents = "Documents", archives = "Archives and installers", other = "Everything else"

    private static let videoExt: Set<String> = ["mp4", "mov", "m4v", "mkv", "avi", "webm"]
    private static let photosExt: Set<String> = ["jpg", "jpeg", "heic", "png", "gif", "raw", "dng", "tiff", "psd", "webp", "cr2", "arw"]
    private static let audioExt: Set<String> = ["mp3", "m4a", "wav", "aif", "aiff", "flac", "aac", "caf"]
    private static let documentsExt: Set<String> = ["pdf", "doc", "docx", "pages", "xls", "xlsx", "numbers", "ppt", "pptx", "key", "txt", "md", "rtf", "csv", "epub"]
    private static let archivesExt: Set<String> = ["zip", "gz", "tgz", "bz2", "xz", "7z", "rar", "tar", "dmg", "pkg", "xip", "iso"]
    private static let developerFolders: Set<String> = ["node_modules", "deriveddata", "developer", ".gradle", ".cargo", ".rustup", ".npm", "site-packages", ".git", ".venv", "target"]
    private static let cacheFolders: Set<String> = ["caches", "cache", ".cache", "logs", "code cache", "gpucache"]

    /// What a folder means for everything inside it, if anything.
    static func ofFolder(_ name: String) -> FileKind? {
        let lower = name.lowercased()
        if lower.hasSuffix(".app") { return .apps }
        if developerFolders.contains(lower) { return .developer }
        if cacheFolders.contains(lower) { return .caches }
        return nil
    }

    static func ofFile(_ ext: String) -> FileKind {
        if videoExt.contains(ext) { return .video }
        if photosExt.contains(ext) { return .photos }
        if audioExt.contains(ext) { return .audio }
        if documentsExt.contains(ext) { return .documents }
        if archivesExt.contains(ext) { return .archives }
        if ContentProfile.sourceExt.contains(ext) { return .developer }
        if ContentProfile.cacheExt.contains(ext) { return .caches }
        return .other
    }
}

public struct Tally: Identifiable, Sendable {
    public var id: String { label }
    public let label: String
    public var bytes: Int64 = 0
    public var count: Int = 0
}

/// Breakdown of one scan tree, computed in a single pass.
public struct StorageReport: Sendable {
    public var kinds: [Tally] = []
    public var ages: [Tally] = []
    public var extensions: [Tally] = []
    public var sizes: [Tally] = []
    public var largestFiles: [FileNode] = []
    public var largestFolders: [FileNode] = []
    public var totalBytes: Int64 = 0
    public var totalFiles: Int = 0
    public var unreadableCount = 0
    /// A few of the folders that could not be read.
    public var unreadable: [String] = []

    public static let ageLabels = ["Past week", "Past month", "Past 6 months", "Past year", "1 to 2 years", "Older"]
    static let ageLimits: [Double] = [7, 30, 182, 365, 730]
    public static let sizeLabels = ["Under 1 MB", "1 to 10 MB", "10 to 100 MB", "100 MB to 1 GB", "Over 1 GB"]
    static let sizeLimits: [Int64] = [1_000_000, 10_000_000, 100_000_000, 1_000_000_000]

    public init() {}

    public static func build(_ root: FileNode, now: Date = Date()) -> StorageReport {
        var kinds = Dictionary(uniqueKeysWithValues: FileKind.allCases.map { ($0, Tally(label: $0.rawValue)) })
        var ages = ageLabels.map { Tally(label: $0) }
        var sizes = sizeLabels.map { Tally(label: $0) }
        var ext: [String: Tally] = [:]
        var files: [FileNode] = [], folders: [FileNode] = []

        func trim(_ list: inout [FileNode], to n: Int) {
            list.sort { $0.size > $1.size }
            if list.count > n { list.removeLast(list.count - n) }
        }
        var unreadable: [String] = [], unreadableCount = 0
        func visit(_ node: FileNode, inherited: FileKind?) {
            if node.inaccessible {
                unreadableCount += 1
                if unreadable.count < 12 { unreadable.append(node.path) }
            }
            if node.isDirectory {
                // A folder is interesting when no single child explains most of its size.
                if node !== root, node.size > 50_000_000, (node.children.first?.size ?? 0) < node.size * 3 / 4 {
                    folders.append(node)
                    if folders.count > 400 { trim(&folders, to: 100) }
                }
                let kind = inherited ?? FileKind.ofFolder(node.name)
                for child in node.children { visit(child, inherited: kind) }
                return
            }
            let e = (node.name as NSString).pathExtension.lowercased()
            let kind = inherited ?? FileKind.ofFile(e)
            kinds[kind]!.bytes += node.size; kinds[kind]!.count += 1
            if let modified = node.modified {
                let days = now.timeIntervalSince(modified) / 86_400
                let i = ageLimits.firstIndex { days <= $0 } ?? ageLimits.count
                ages[i].bytes += node.size; ages[i].count += 1
            }
            let s = sizeLimits.firstIndex { node.size < $0 } ?? sizeLimits.count
            sizes[s].bytes += node.size; sizes[s].count += 1
            let key = e.isEmpty || e.count > 10 ? "no extension" : "." + e
            ext[key, default: Tally(label: key)].bytes += node.size
            ext[key]!.count += 1
            if node.size > 10_000_000 {
                files.append(node)
                if files.count > 400 { trim(&files, to: 100) }
            }
        }
        visit(root, inherited: nil)
        trim(&files, to: 50); trim(&folders, to: 25)
        var report = StorageReport()
        report.kinds = FileKind.allCases.compactMap { kinds[$0] }.filter { $0.bytes > 0 }.sorted { $0.bytes > $1.bytes }
        report.ages = ages
        report.sizes = sizes
        report.extensions = Array(ext.values.sorted { $0.bytes > $1.bytes }.prefix(15))
        report.largestFiles = files
        report.largestFolders = folders
        report.totalBytes = root.size
        report.totalFiles = root.fileCount
        report.unreadable = unreadable
        report.unreadableCount = unreadableCount
        return report
    }

    public func markdown(title: String, date: Date) -> String {
        var out = "# Diskectomy storage report: \(title)\n\n\(date.formatted(date: .long, time: .shortened))\n\n"
        out += "\(Format.bytes(totalBytes)) in \(Format.plural(totalFiles, "file"))\n"
        func table(_ heading: String, _ rows: [Tally]) {
            out += "\n## \(heading)\n\n| Group | Size | Files |\n|---|---:|---:|\n"
            for r in rows { out += "| \(r.label) | \(Format.bytes(r.bytes)) | \(Format.count(r.count)) |\n" }
        }
        table("By kind", kinds); table("By last change", ages); table("By file size", sizes); table("By extension", extensions)
        for (heading, nodes) in [("Largest folders", largestFolders), ("Largest files", largestFiles)] {
            out += "\n## \(heading)\n\n"
            for n in nodes.prefix(25) { out += "- \(Format.bytes(n.size))  `\(n.path)`\n" }
        }
        return out
    }
}

public extension FileKind {
    /// What a file or folder mostly is. A folder takes the kind of its largest contents unless its name says it.
    static func guess(_ node: FileNode) -> FileKind {
        var n = node
        while true {
            if n.isDirectory {
                if let k = ofFolder(n.name) { return k }
                guard let first = n.children.first else { return .other }
                n = first
            } else { return ofFile((n.name as NSString).pathExtension.lowercased()) }
        }
    }
}
