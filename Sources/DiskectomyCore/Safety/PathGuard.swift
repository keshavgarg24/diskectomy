import Foundation

/// The hard safety wall. Every removal in the app passes through here, whatever the advisor,
/// the model or the user asked for. It answers one question: may this path be removed at all?
public struct PathGuard: Sendable {
    public let home: String
    private let ownBundle: String?

    public init(home: String = NSHomeDirectory(), ownBundle: String? = Bundle.main.bundlePath) {
        self.home = PathGuard.canonical(home)
        self.ownBundle = ownBundle.flatMap { $0.hasSuffix(".app") ? PathGuard.canonical($0) : nil }
    }

    /// Folders that must stay. Things inside them may still be removable.
    private static let keepFolders = [
        "", "Library", "Documents", "Desktop", "Downloads", "Pictures", "Movies", "Music", "Public",
        "Applications", ".Trash", ".cache", ".config", ".local", ".npm", ".cargo", ".gradle", ".m2",
        "Library/Application Support", "Library/Caches", "Library/Logs", "Library/Preferences",
        "Library/Containers", "Library/Group Containers", "Library/Developer", "Library/Developer/Xcode",
        "Library/LaunchAgents", "Library/Saved Application State", "Library/WebKit",
        "Library/HTTPStorages", "Library/Cookies", "Library/Application Support/MobileSync",
        "Library/Application Support/MobileSync/Backup",
    ]

    /// Nothing at or inside these may be removed.
    private static let sealedFolders: [(String, String)] = [
        ("Library/Keychains", "your saved passwords and certificates"),
        (".ssh", "your SSH keys"),
        (".gnupg", "your encryption keys"),
        ("Library/Mobile Documents", "iCloud Drive. Removing files here also removes them from your other devices"),
        ("Library/CloudStorage", "synced cloud storage. Removing files here also removes them online"),
        ("Library/Messages", "your Messages history"),
        ("Library/Mail", "your mail database"),
        ("Library/Accounts", "your system accounts"),
        ("Library/Calendars", "your calendars"),
        ("Library/Application Support/AddressBook", "your contacts"),
        ("Library/Application Support/com.apple.TCC", "macOS privacy permissions"),
        ("Library/Application Support/Diskectomy", "Diskectomy's own history"),
    ]

    /// Package folders that must never be edited from the inside.
    private static let sealedPackages = [".photoslibrary", ".musiclibrary", ".tvlibrary", ".aplibrary", ".fcpbundle"]

    /// Returns why the path is protected, or nil when removal is allowed.
    public func blockReason(_ url: URL) -> String? {
        let raw = url.path
        guard raw.hasPrefix("/"), !url.pathComponents.contains("..") else { return "The path is not a plain absolute path." }
        // Resolve links in the parent so a linked folder cannot smuggle a protected target past the checks.
        // The last component is left alone: removing a link removes only the link.
        let parent = PathGuard.canonical(url.deletingLastPathComponent().path)
        let path = parent == "/" ? "/" + url.lastPathComponent : parent + "/" + url.lastPathComponent
        let lower = path.lowercased()          // the default Mac file system ignores case
        let homeLower = home.lowercased()

        if let own = ownBundle?.lowercased(), lower == own || lower.hasPrefix(own + "/") {
            return "This is Diskectomy itself."
        }

        if lower == homeLower || lower.hasPrefix(homeLower + "/") {
            let rel = String(lower.dropFirst(homeLower.count).drop(while: { $0 == "/" }))
            if PathGuard.keepFolders.contains(where: { $0.lowercased() == rel }) {
                return "macOS and your apps expect this folder to exist. Choose items inside it instead."
            }
            // Attachments people were sent live in numbered folders under Messages. One of those folders, or a file in
            // it, may be removed. The message database, the Attachments folder and its numbered parents stay sealed.
            let sentAttachment = rel.hasPrefix("library/messages/attachments/") && rel.split(separator: "/").count >= 6
            for (folder, what) in PathGuard.sealedFolders where !(sentAttachment && folder == "Library/Messages") {
                let f = folder.lowercased()
                if rel == f || rel.hasPrefix(f + "/") { return "This holds \(what)." }
            }
            let parts = rel.split(separator: "/").dropLast()
            if parts.contains(where: { part in PathGuard.sealedPackages.contains { part.hasSuffix($0) } }) {
                return "This is inside a media library. Manage it from the app that owns the library."
            }
            return nil
        }

        let parts = lower.split(separator: "/").map(String.init)
        // Third-party apps in /Applications (optionally one folder deep) can be uninstalled.
        if parts.first == "applications", parts.count >= 2, parts.count <= 3, parts.last!.hasSuffix(".app") {
            if parts.last == "safari.app" { return "This app is part of macOS." }
            return nil
        }
        if parts.count >= 3, parts[0] == "users", parts[1] == "shared" { return nil }
        return "This is outside your home folder. Diskectomy never removes macOS or shared system files."
    }

    public func allows(_ url: URL) -> Bool { blockReason(url) == nil }

    /// Resolve symlinks with realpath so /var and /private/var compare equal.
    static func canonical(_ path: String) -> String {
        var buffer = [CChar](repeating: 0, count: Int(PATH_MAX))
        if realpath(path, &buffer) != nil { return String(cString: buffer) }
        let url = URL(fileURLWithPath: path)
        if url.path == "/" { return "/" }
        let parent = canonical(url.deletingLastPathComponent().path)
        return parent == "/" ? "/" + url.lastPathComponent : parent + "/" + url.lastPathComponent
    }
}
