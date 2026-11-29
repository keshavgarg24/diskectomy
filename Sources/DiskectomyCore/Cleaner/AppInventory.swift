import AppKit
import Foundation

public struct InstalledApp: Identifiable, Hashable, Sendable {
    public var id: String { url.path }
    public let name: String
    public let bundleID: String
    public let url: URL
    public var size: Int64
    public var isApple: Bool { bundleID.hasPrefix("com.apple.") }
    public init(name: String, bundleID: String, url: URL, size: Int64) {
        self.name = name; self.bundleID = bundleID; self.url = url; self.size = size
    }
}

public struct AppLeftover: Identifiable, Hashable, Sendable {
    public var id: String { bundleID }
    public let bundleID: String
    public var items: [JunkItem]
    public var size: Int64 { items.reduce(0) { $0 + $1.size } }

    /// "com.vendor.AppName" reads as "AppName"; generic endings such as "helper" are skipped.
    public var displayName: String {
        let generic: Set<String> = ["client", "app", "desktop", "console", "helper", "mac", "macos", "agent", "electron", "launcher", "main"]
        var parts = bundleID.split(separator: ".").map(String.init)
        while parts.count > 2, let last = parts.last, generic.contains(last.lowercased()) { parts.removeLast() }
        let name = parts.last ?? bundleID
        return name.prefix(1).uppercased() + name.dropFirst()
    }
}

public struct AppInventory {
    private let env: ScanEnvironment
    private let advisor: Advisor
    /// Asks Launch Services whether an app with this id exists anywhere.
    private let isRegistered: (String) -> Bool

    public init(env: ScanEnvironment, isRegistered: @escaping (String) -> Bool = {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil
    }) {
        self.env = env
        self.advisor = Advisor(env: env)
        self.isRegistered = isRegistered
    }

    private static let dataRoots: [(path: String, suffix: String)] = [
        ("Library/Application Support", ""), ("Library/Caches", ""), ("Library/Containers", ""),
        ("Library/HTTPStorages", ""), ("Library/WebKit", ""), ("Library/Logs", ""),
        ("Library/Saved Application State", ".savedState"), ("Library/Preferences", ".plist"),
        ("Library/LaunchAgents", ".plist"), ("Library/Cookies", ".binarycookies"),
    ]

    public func installedApps(measure: Bool = true) -> [InstalledApp] {
        let roots = ["/Applications", env.home + "/Applications", "/System/Applications", "/System/Applications/Utilities",
                     "/Applications/Utilities", "/Library/Application Support/Setapp/Applications"]
        var out: [InstalledApp] = []
        var seen = Set<String>()
        let fm = FileManager.default
        for root in roots {
            for name in (try? fm.contentsOfDirectory(atPath: root)) ?? [] {
                let path = root + "/" + name
                let candidates = name.hasSuffix(".app") ? [path]
                    : ((try? fm.contentsOfDirectory(atPath: path)) ?? []).filter { $0.hasSuffix(".app") }.map { path + "/" + $0 }
                for appPath in candidates {
                    guard let bundle = Bundle(path: appPath), let id = bundle.bundleIdentifier, seen.insert(id).inserted else { continue }
                    let info = bundle.infoDictionary
                    let display = (info?["CFBundleDisplayName"] as? String) ?? (info?["CFBundleName"] as? String)
                        ?? URL(fileURLWithPath: appPath).deletingPathExtension().lastPathComponent
                    let size = !measure || appPath.hasPrefix("/System") ? 0 : DirectorySize.of(appPath)
                    out.append(InstalledApp(name: display, bundleID: id, url: URL(fileURLWithPath: appPath), size: size))
                }
            }
        }
        return out.sorted { $0.size > $1.size }
    }

    private func entries() -> [(base: String, name: String, root: String, suffix: String)] {
        Self.dataRoots.flatMap { root, suffix in
            ((try? FileManager.default.contentsOfDirectory(atPath: env.home + "/" + root)) ?? []).compactMap { name in
                guard suffix.isEmpty || name.hasSuffix(suffix) else { return nil }
                return (String(name.dropLast(suffix.count)), name, root, suffix)
            }
        }
    }

    private func item(_ path: String, known: KnownLocation, owners: [String]) -> JunkItem {
        let url = URL(fileURLWithPath: path)
        let modified = DirectorySize.modified(path)
        var found = JunkItem(name: env.relative(path), url: url, size: DirectorySize.of(path), modified: modified, mode: .trash,
                             ownerHints: owners, assessment: advisor.assess(url, known: known, ownerHints: owners, modified: modified))
        found.selected = false
        return found
    }

    private static func vendor(_ id: String) -> String? {
        let parts = id.split(separator: ".")
        return parts.count >= 2 ? (parts[0] + "." + parts[1]).lowercased() : nil
    }

    /// A launch agent whose program still exists belongs to something that is still here.
    private func agentIsAlive(_ path: String) -> Bool {
        guard let plist = NSDictionary(contentsOfFile: path) else { return true }
        let program = (plist["Program"] as? String) ?? (plist["ProgramArguments"] as? [String])?.first
        guard let program else { return true }
        return !program.hasPrefix("/") || FileManager.default.fileExists(atPath: program)
    }

    /// Data that seems to belong to apps that are gone. It is a deduction, so nothing is ever preselected.
    public func leftovers(installed: [InstalledApp]) -> [AppLeftover] {
        let running = env.runningApps().map(\.bundleID)
        let present = Set((installed.map(\.bundleID) + running).map { $0.lowercased() })
        let vendors = Set((installed.map(\.bundleID) + running).compactMap(Self.vendor))
        var found: [String: [JunkItem]] = [:]
        for entry in entries() {
            let id = entry.base
            let parts = id.split(separator: ".")
            guard parts.count >= 3, !id.contains(" "), !id.lowercased().hasPrefix("com.apple."),
                  !id.lowercased().hasPrefix("com.keshavgarg.diskectomy"), !present.contains(id.lowercased()),
                  let vendor = Self.vendor(id), !vendors.contains(vendor), !isRegistered(id) else { continue }
            let path = env.home + "/" + entry.root + "/" + entry.name
            if entry.root == "Library/LaunchAgents", agentIsAlive(path) { continue }
            let piece = item(path, known: KnownLocation(.review,
                "No installed app has this ID. Command line tools and plug-ins can look like this too.",
                consequence: "Settings and saved data for that software are lost."), owners: [id])
            if piece.size > 0, piece.assessment.removable { found[id, default: []].append(piece) }
        }
        return found.map { AppLeftover(bundleID: $0.key, items: $0.value.sorted { $0.size > $1.size }) }.sorted { $0.size > $1.size }
    }

    private static let genericNames: Set<String> = ["app", "code", "google", "microsoft", "adobe", "apple", "data", "helper", "update", "updater", "cache", "caches", "logs"]

    /// Sub-components that legitimately appear after a bundle ID in data-directory names.
    private static let knownIDExtras: Set<String> = [
        "savedstate", "helper", "agent", "xpc", "extension", "widget",
        "fileprovider", "share", "crashreporter", "sparkle",
    ]

    /// Data belonging to one app. Only exact ID matches are pre-selected.
    /// A prefix match (com.vendor.App.Helper) is treated as review-only unless the
    /// extra segment is a recognised data-storage component and the ID has ≥ 3 parts.
    public func relatedFiles(for app: InstalledApp) -> [JunkItem] {
        let id = app.bundleID.lowercased(), appName = app.name.lowercased()
        let idSegments = id.split(separator: ".").count
        return entries().compactMap { entry -> JunkItem? in
            let base = entry.base.lowercased()
            let exactID = base == id
            let prefixID = !exactID && base.hasPrefix(id + ".")
            let trustedPrefix = prefixID && idSegments >= 3 && {
                let extra = String(base.dropFirst(id.count + 1)).split(separator: ".").first.map { String($0) } ?? ""
                return Self.knownIDExtras.contains(extra)
            }()
            let byName = !exactID && !prefixID && entry.suffix.isEmpty
                && base == appName && appName.count >= 4 && !Self.genericNames.contains(appName)
            guard exactID || trustedPrefix || byName else { return nil }
            let known: KnownLocation
            if exactID {
                known = KnownLocation(.remove, "Named with this app's ID.", consequence: "This app's settings and data go with it.", trusted: true)
            } else if trustedPrefix {
                known = KnownLocation(.review, "Sub-component of this app's ID.", consequence: "A helper, extension or sub-data folder for this app.", trusted: false)
            } else {
                known = KnownLocation(.review, "Only the folder name matches the app. Another product could own it.", consequence: "Check the contents first.")
            }
            var piece = item(env.home + "/" + entry.root + "/" + entry.name, known: known, owners: [app.bundleID, app.name])
            // Only exact ID matches are ever pre-selected; prefix and name matches always need a user tick.
            piece.selected = exactID && piece.assessment.removable
            return piece.size > 0 && piece.assessment.removable ? piece : nil
        }.sorted { $0.size > $1.size }
    }
}
