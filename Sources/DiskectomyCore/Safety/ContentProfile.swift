import Foundation

/// A bounded look inside a file or folder: names, types and a few markers. Contents are never read.
public struct ContentProfile: Sendable {
    public var sampled = 0
    public var cacheLike = 0, documents = 0, media = 0, source = 0, databases = 0, installers = 0
    public var secretNames: [String] = []
    public var hasGitRepository = false
    public var hasCacheTag = false
    public var hasVirtualDisk = false
    /// The look stopped at its limit, so something may not have been seen.
    public var truncated = false

    public init() {}

    static let cacheExt: Set<String> = ["cache", "tmp", "temp", "log", "pyc", "pyo", "o", "obj", "class", "pcm", "pch", "d", "dia", "swiftmodule", "tsbuildinfo", "blob", "crdownload", "part"]
    static let documentExt: Set<String> = ["doc", "docx", "pages", "xls", "xlsx", "numbers", "ppt", "pptx", "key", "pdf", "txt", "md", "rtf", "csv", "psd", "ai", "sketch", "fig", "epub"]
    static let mediaExt: Set<String> = ["jpg", "jpeg", "heic", "png", "gif", "raw", "dng", "tiff", "mp4", "mov", "m4v", "mkv", "avi", "mp3", "m4a", "wav", "aif", "aiff", "flac", "logicx", "band"]
    static let sourceExt: Set<String> = ["swift", "py", "js", "ts", "tsx", "jsx", "java", "kt", "c", "cc", "cpp", "h", "m", "rs", "go", "rb", "php", "cs"]
    static let databaseExt: Set<String> = ["sqlite", "sqlite3", "db", "realm", "storedata", "sqlite-wal"]
    static let installerExt: Set<String> = ["dmg", "pkg", "xip", "iso", "mpkg"]
    /// Exact file names that usually hold logins or private keys.
    static let secretExact: Set<String> = ["token", "stored_tokens", "credentials", "credentials.json", "auth.json", ".env", ".netrc", ".npmrc", ".pypirc", "id_rsa", "id_ed25519", "secrets.json"]
    static let secretExt: Set<String> = ["p12", "pfx", "keychain", "keychain-db", "ovpn", "mobileprovision"]

    mutating func add(name: String, isDirectory: Bool) {
        let lower = name.lowercased()
        if isDirectory {
            if lower == ".git" { hasGitRepository = true }
            return
        }
        sampled += 1
        if lower == "cachedir.tag" { hasCacheTag = true }
        let ext = (lower as NSString).pathExtension
        if ["vmdk", "qcow2", "vdi", "vhd", "vhdx", "hdd"].contains(ext) || lower == "docker.raw" { hasVirtualDisk = true }
        if Self.secretExact.contains(lower) || Self.secretExt.contains(ext) { if secretNames.count < 3 { secretNames.append(name) } }
        if Self.cacheExt.contains(ext) { cacheLike += 1 }
        else if Self.documentExt.contains(ext) { documents += 1 }
        else if Self.mediaExt.contains(ext) { media += 1 }
        else if Self.sourceExt.contains(ext) { source += 1 }
        else if Self.databaseExt.contains(ext) { databases += 1 }
        else if Self.installerExt.contains(ext) { installers += 1 }
    }

    public func share(_ n: Int) -> Double { sampled > 0 ? Double(n) / Double(sampled) : 0 }

    /// Breadth-first so that shallow, telling files (a token, a .git folder) are seen before the limit.
    public static func sample(_ url: URL, limit: Int = 1500, maxDepth: Int = 5) -> ContentProfile {
        var profile = ContentProfile()
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { return profile }
        if !isDir.boolValue { profile.add(name: url.lastPathComponent, isDirectory: false); return profile }
        var queue: [(String, Int)] = [(url.path, 0)]
        var next = 0, seen = 0
        while next < queue.count, seen < limit {
            let (dir, depth) = queue[next]; next += 1
            guard let names = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for name in names {
                let full = dir + "/" + name
                var st = stat()
                guard lstat(full, &st) == 0 else { continue }
                let directory = (st.st_mode & S_IFMT) == S_IFDIR
                profile.add(name: name, isDirectory: directory)
                if directory, depth + 1 < maxDepth { queue.append((full, depth + 1)) }
                seen += 1
                if seen >= limit { break }
            }
        }
        profile.truncated = seen >= limit
        return profile
    }
}
