import AppKit
import Foundation

public struct RunningApp: Hashable, Sendable {
    public let bundleID: String
    public let name: String
    public init(bundleID: String, name: String) { self.bundleID = bundleID; self.name = name }
}

/// Everything the engine learns about the machine, injected so checks can run against a fake home folder.
public struct ScanEnvironment: @unchecked Sendable {
    public var home: String
    public var now: Date
    /// Asked again right before removal, so an app opened after the scan is still noticed.
    public var runningApps: () -> [RunningApp]
    public var installedAppNames: [String]
    public var apps: [KnownApp]
    /// Command lines of running processes, so tools without a window are noticed too.
    public var runningProcesses: () -> [String]
    public var guardWall: PathGuard
    /// Paths the user asked Diskectomy to always keep.
    public var kept: Set<String> = []

    public init(home: String = NSHomeDirectory(), now: Date = Date(), installedAppNames: [String] = [],
                runningApps: @escaping () -> [RunningApp] = ScanEnvironment.liveRunningApps,
                apps: [KnownApp] = [], runningProcesses: @escaping () -> [String] = ScanEnvironment.liveProcesses) {
        self.apps = apps
        self.runningProcesses = runningProcesses
        self.home = PathGuard.canonical(home)
        self.now = now
        self.installedAppNames = installedAppNames
        self.runningApps = runningApps
        self.guardWall = PathGuard(home: home)
    }

    public static func liveRunningApps() -> [RunningApp] {
        NSWorkspace.shared.runningApplications.compactMap { app in
            guard let id = app.bundleIdentifier else { return nil }
            return RunningApp(bundleID: id, name: app.localizedName ?? id)
        }
    }

    public static func liveProcesses() -> [String] {
        Shell.run("/bin/ps", ["-axo", "command="]).output.split(separator: "\n").map(String.init)
    }

    /// Which tool writes into which place, and what its process is called.
    private static let toolPlaces: [(String, [String])] = [
        (".npm", ["npm"]), ("pnpm", ["pnpm"]), ("yarn", ["yarn"]), (".gradle", ["gradle", "gradlew", "gradledaemon"]),
        (".m2", ["mvn"]), (".cargo", ["cargo", "rustc"]), ("pip", ["pip", "pip3"]), (".cache/uv", ["uv"]),
        ("homebrew", ["brew", "brew.sh"]), ("go-build", ["go"]), ("deriveddata", ["xcodebuild"]), ("cocoapods", ["pod"]),
        (".bun", ["bun"]), ("node_modules", ["npm", "pnpm", "yarn"]),
    ]

    /// The name of a running command line tool that uses this path, if any.
    public func runningTool(for path: String, processes: () -> [String]) -> String? {
        let rel = relative(path).lowercased()
        let wanted = Set(Self.toolPlaces.filter { rel.contains($0.0) }.flatMap(\.1))
        guard !wanted.isEmpty else { return nil }
        for line in processes() {
            // The program and its first arguments: "node /usr/local/bin/npm install" is npm.
            for word in line.lowercased().split(separator: " ").prefix(3) {
                let name = String(word.split(separator: "/").last ?? word)
                if wanted.contains(name) { return name }
                if wanted.contains("gradledaemon"), name.hasSuffix(".gradledaemon") { return "Gradle" }
            }
        }
        return nil
    }

    /// True when the path is, or sits inside, something the user chose to keep. Links are resolved first,
    /// so the same file reached by another spelling is still protected.
    public func isKept(_ path: String) -> Bool {
        guard !kept.isEmpty else { return false }
        let real = PathGuard.canonical(path)
        return kept.map(PathGuard.canonical).contains { real == $0 || real.hasPrefix($0 + "/") }
    }

    /// True when removing the path would also remove something the user chose to keep.
    public func holdsKept(_ path: String) -> Bool {
        guard !kept.isEmpty else { return false }
        let real = PathGuard.canonical(path) + "/"
        return kept.map(PathGuard.canonical).contains { $0.hasPrefix(real) }
    }

    public func relative(_ path: String) -> String {
        path.hasPrefix(home + "/") ? String(path.dropFirst(home.count + 1)) : path
    }

    /// Folder names that do not spell out the app that owns them.
    private static let aliases: [String: [String]] = [
        "google": ["com.google.chrome"], "bravesoftware": ["com.brave.browser"],
        "firefox": ["org.mozilla.firefox"], "mozilla": ["org.mozilla.firefox"],
        "microsoft edge": ["com.microsoft.edgemac"], "code": ["com.microsoft.vscode"],
        "jetbrains": ["com.jetbrains."], "deriveddata": ["com.apple.dt.xcode"], "slack": ["com.tinyspeck.slackmacgap"],
    ]

    /// The name of a running app that owns one of these folder names, if any.
    public func runningOwner(of hints: [String], in apps: [RunningApp]) -> String? {
        for hint in hints.map({ $0.lowercased() }) where hint.count > 2 {
            let wanted = Self.aliases[hint] ?? []
            for app in apps {
                let id = app.bundleID.lowercased()
                if id.hasPrefix("com.keshavgarg.diskectomy") { continue }
                if hint == id || hint.hasPrefix(id + ".") || hint == app.name.lowercased()
                    || wanted.contains(where: { id.hasPrefix($0) }) { return app.name }
            }
        }
        return nil
    }
}
