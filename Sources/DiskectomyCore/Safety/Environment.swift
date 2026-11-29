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
    public var guardWall: PathGuard

    public init(home: String = NSHomeDirectory(), now: Date = Date(), installedAppNames: [String] = [],
                runningApps: @escaping () -> [RunningApp] = ScanEnvironment.liveRunningApps) {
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
