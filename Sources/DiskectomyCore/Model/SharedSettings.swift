import Foundation

/// Settings that the app and the command-line tool both read, kept in the app's own preferences.
public enum SharedSettings {
    public static let domain = "com.keshavgarg.diskectomy"
    private static var defaults: UserDefaults { UserDefaults(suiteName: domain) ?? .standard }

    public static var keepDays: Int {
        get { defaults.object(forKey: "keepDays") as? Int ?? Vault.defaultDays }
        set { defaults.set(newValue, forKey: "keepDays") }
    }
    public static var policy: VaultPolicy {
        get { VaultPolicy(rawValue: defaults.string(forKey: "vaultPolicy") ?? "") ?? .smart }
        set { defaults.set(newValue.rawValue, forKey: "vaultPolicy") }
    }
    public static var kept: Set<String> {
        get { Set(defaults.stringArray(forKey: "keptPaths") ?? []) }
        set { defaults.set(newValue.sorted(), forKey: "keptPaths") }
    }
}

public enum AppInfo {
    /// Checked against Info.plist by scripts/build-app.sh, so the command-line tool never reports a stale version.
    public static let version = "1.2.0"
}
