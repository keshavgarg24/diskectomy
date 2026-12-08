import Foundation

/// The `diskectomy` command that ships inside the app. Installing it puts a link to it in /usr/local/bin.
public enum CommandLineTool {
    public static let link = "/usr/local/bin/diskectomy"

    public static func bundled(in app: String = Bundle.main.bundlePath) -> String? {
        let path = app + "/Contents/Resources/diskectomy"
        return app.hasSuffix(".app") && FileManager.default.isExecutableFile(atPath: path) ? path : nil
    }

    public static var isInstalled: Bool {
        guard let target = try? FileManager.default.destinationOfSymbolicLink(atPath: link) else { return false }
        return FileManager.default.isExecutableFile(atPath: target)
    }

    /// Asks for the administrator password, then links the command. Returns an error message, or nil on success.
    public static func install() -> String? {
        guard let path = bundled() else { return "The command is only inside the installed app. Move Diskectomy to Applications first." }
        // The path goes into a shell command, so only plain characters are allowed.
        guard path.allSatisfy({ $0.isLetter || $0.isNumber || "/ ._-".contains($0) }) else { return "The app is in a folder whose name has unusual characters. Move it to Applications." }
        return Shell.runAsAdmin("/bin/mkdir -p /usr/local/bin && /bin/ln -sf '\(path)' \(link)")
    }
}
