import Foundation

/// APFS snapshots, read and removed with Apple's own tmutil.
public struct LocalSnapshot: Identifiable, Hashable, Sendable {
    public let id: String
    public let date: Date?
    /// Only Time Machine snapshots can be removed here. macOS manages its update snapshots itself.
    public let stamp: String?

    public static func parse(_ listing: String) -> [LocalSnapshot] {
        listing.split(separator: "\n").compactMap { line in
            let name = line.trimmingCharacters(in: .whitespaces)
            guard name.hasPrefix("com.apple.") else { return nil }
            var stamp: String?
            if name.hasPrefix("com.apple.TimeMachine."),
               let range = name.range(of: #"\d{4}-\d{2}-\d{2}-\d{6}"#, options: .regularExpression) {
                stamp = String(name[range])
            }
            let format = DateFormatter()
            format.locale = Locale(identifier: "en_US_POSIX")
            format.dateFormat = "yyyy-MM-dd-HHmmss"
            return LocalSnapshot(id: name, date: stamp.flatMap(format.date(from:)), stamp: stamp)
        }
    }

    public static func list() -> [LocalSnapshot] {
        parse(Shell.run("/usr/bin/tmutil", ["listlocalsnapshots", "/"]).output)
    }

    /// Needs an administrator, so macOS shows its own password window. The app never sees the password.
    /// Returns nil on success, "Canceled", or an error message.
    public static func delete(_ snapshot: LocalSnapshot) -> String? {
        guard let stamp = snapshot.stamp else { return "macOS manages this snapshot." }
        return Shell.runAsAdmin("/usr/bin/tmutil deletelocalsnapshots \(stamp)")
    }

    public static func thinAll() -> String? { Shell.runAsAdmin("/usr/bin/tmutil thinlocalsnapshots / 9999999999999 4") }
}

public enum Shell {
    public static func run(_ launchPath: String, _ args: [String]) -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = args
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do { try process.run() } catch { return (-1, error.localizedDescription) }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    /// Runs osascript as its own process: NSAppleScript is only safe on the main thread.
    /// Only fixed commands with a validated date stamp are ever passed in.
    static func runAsAdmin(_ command: String) -> String? {
        let result = run("/usr/bin/osascript", ["-e", "do shell script \"\(command)\" with administrator privileges"])
        if result.status == 0 { return nil }
        return result.output.contains("-128") ? "Canceled" : result.output.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
