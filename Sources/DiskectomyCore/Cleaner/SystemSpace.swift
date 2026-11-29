import Foundation

/// Large things Diskectomy shows but will not remove, with the supported way to deal with each.
public struct SystemSpaceItem: Identifiable, Sendable {
    public var id: String { title }
    public let title: String
    public let bytes: Int64?
    public let advice: String

    public static func survey(home: String = NSHomeDirectory()) -> [SystemSpaceItem] {
        let candidates: [(String, [String], String)] = [
            ("Memory swap and sleep image", ["/private/var/vm"], "macOS manages these. Restarting your Mac shrinks swap."),
            ("Aerial wallpapers and screen savers", ["/Library/Application Support/com.apple.idleassetsd/Customer"], "Choose a still wallpaper and screen saver in System Settings. macOS controls these files."),
            ("Docker disk image", [home + "/Library/Containers/com.docker.docker/Data/vms"], "Use Docker Desktop, or run “docker system prune”. Deleting the file loses your containers and volumes."),
            ("Simulator runtimes", ["/Library/Developer/CoreSimulator/Volumes", "/Library/Developer/CoreSimulator/Images"], "Remove old runtimes in Xcode under Settings, then Components."),
        ]
        return candidates.compactMap { title, paths, advice in
            let bytes = paths.reduce(Int64(0)) { $0 + DirectorySize.of($1) }
            return bytes > 50_000_000 ? SystemSpaceItem(title: title, bytes: bytes, advice: advice) : nil
        }
    }
}
