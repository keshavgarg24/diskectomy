import AppIntents
import DiskectomyCore
import Foundation

/// Actions for Siri, Shortcuts and Spotlight. Anything that removes files asks first, keeps what it removes for
/// recovery, and only ever touches items judged "Safe to remove".

private func homeEnvironment() -> ScanEnvironment {
    let home = NSHomeDirectory()
    let apps = AppInventory(env: ScanEnvironment(home: home)).installedApps(measure: false)
    var env = ScanEnvironment(home: home, installedAppNames: apps.map(\.name),
                              apps: apps.map { KnownApp(name: $0.name, bundleID: $0.bundleID, path: $0.url.path) })
    env.kept = SharedSettings.kept
    return env
}

struct MacStorageIntent: AppIntent {
    static var title: LocalizedStringResource = "How full is my Mac"
    static var description = IntentDescription("Says how full your Mac's disk is and how much Diskectomy found that is safe to remove.")

    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let volume = VolumeInfo.current()
        let text = LastCheck.saved?.spoken(volume: volume)
            ?? "\(volume.name) is \(Format.percent(volume.usedFraction)) full with \(Format.bytes(volume.available)) free. Ask Diskectomy to check what can be cleaned for more."
        return .result(value: text, dialog: IntentDialog(stringLiteral: text))
    }
}

struct CheckCleanableIntent: AppIntent {
    static var title: LocalizedStringResource = "Check what can be cleaned"
    static var description = IntentDescription("Looks for junk on your Mac and tells you how much is safe to remove. Nothing is removed.")

    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let env = homeEnvironment()
        let categories = await Task.detached(priority: .userInitiated) { () -> [JunkCategory] in var s = JunkScanner(env: env); return s.scan() }.value
        let check = LastCheck(categories: categories)
        LastCheck.saved = check
        let text = check.safeBytes > 0
            ? "\(Format.bytes(check.safeBytes)) is safe to remove, and \(Format.bytes(check.reviewBytes)) needs a look first."
            : "Nothing is safe to remove right now. \(Format.bytes(check.reviewBytes)) needs a look first."
        return .result(value: text, dialog: IntentDialog(stringLiteral: text))
    }
}

struct CleanSafeItemsIntent: AppIntent {
    static var title: LocalizedStringResource = "Clean safe items"
    static var description = IntentDescription("Removes only the items Diskectomy judges safe to remove, after you confirm. They are kept for recovery.")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let env = homeEnvironment()
        let categories = await Task.detached(priority: .userInitiated) { () -> [JunkCategory] in var s = JunkScanner(env: env); return s.scan() }.value
        let requests = QuickClean.safeRequests(categories)
        let bytes = requests.reduce(0) { $0 + $1.size }
        guard !requests.isEmpty else { return .result(dialog: "Nothing is safe to remove right now.") }
        let days = SharedSettings.keepDays
        let keep = days > 0 ? "You can restore them for \(days) days." : "Recovery is off, so they go to the Trash or are deleted."
        try await requestConfirmation(result: .result(dialog: IntentDialog(stringLiteral: "Remove \(Format.bytes(bytes)) from \(requests.count) safe items? \(keep)")))
        let summary = await Task.detached(priority: .userInitiated) { QuickClean.run(requests, env: env, origin: "Siri") }.value
        LastCheck.saved = LastCheck(categories: [])
        let text = "Removed \(summary.removed) items. \(Format.bytes(summary.freed)) is free again" + (summary.held > 0 ? " and \(Format.bytes(summary.held)) is kept for recovery." : ".")
        return .result(dialog: IntentDialog(stringLiteral: text))
    }
}

struct RecoveryStatusIntent: AppIntent {
    static var title: LocalizedStringResource = "What is in Recovery"
    static var description = IntentDescription("Says how many removed items can still be restored, and how much space they use.")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let items = Vault().items()
        let text = items.isEmpty ? "Recovery is empty."
            : "Recovery holds \(items.count) items using \(Format.bytes(items.reduce(0) { $0 + $1.spaceUsed })). They can be restored for up to \(SharedSettings.keepDays) days."
        return .result(dialog: IntentDialog(stringLiteral: text))
    }
}

struct RestoreRecentIntent: AppIntent {
    static var title: LocalizedStringResource = "Restore what I just removed"
    static var description = IntentDescription("Puts back everything removed in the last day that can still be restored.")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let vault = Vault()
        let recent = vault.items().filter { $0.restorable && Date().timeIntervalSince($0.removedAt) < 86_400 }
        guard !recent.isEmpty else { return .result(dialog: "Nothing removed in the last day can be restored.") }
        try await requestConfirmation(result: .result(dialog: IntentDialog(stringLiteral: "Restore \(recent.count) items removed in the last day?")))
        let wall = homeEnvironment().guardWall
        var restored = 0
        for item in recent { if (try? vault.restore(item, guardWall: wall)) != nil { restored += 1 } }
        return .result(dialog: IntentDialog(stringLiteral: "Restored \(restored) items."))
    }
}

struct OpenCleanUpIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Clean up"
    static var description = IntentDescription("Opens Diskectomy on the Clean up screen so you can review everything before removing it.")
    static var openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set("clean", forKey: "pendingPane")
        return .result()
    }
}

struct DiskectomyShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: MacStorageIntent(), phrases: ["How full is my Mac in \(.applicationName)", "Check my disk space with \(.applicationName)", "\(.applicationName) storage"],
                    shortTitle: "Mac storage", systemImageName: "internaldrive")
        AppShortcut(intent: CheckCleanableIntent(), phrases: ["Check what \(.applicationName) can clean", "Look for junk with \(.applicationName)"],
                    shortTitle: "Check for junk", systemImageName: "stethoscope")
        AppShortcut(intent: CleanSafeItemsIntent(), phrases: ["Clean my Mac with \(.applicationName)", "Clean safe items with \(.applicationName)"],
                    shortTitle: "Clean safe items", systemImageName: "scissors")
        AppShortcut(intent: RecoveryStatusIntent(), phrases: ["What is in \(.applicationName) Recovery"],
                    shortTitle: "Recovery", systemImageName: "arrow.uturn.backward.circle")
        AppShortcut(intent: RestoreRecentIntent(), phrases: ["Undo my last clean in \(.applicationName)", "Restore what I removed with \(.applicationName)"],
                    shortTitle: "Undo last clean", systemImageName: "arrow.uturn.backward")
        AppShortcut(intent: OpenCleanUpIntent(), phrases: ["Open \(.applicationName) Clean up"],
                    shortTitle: "Open Clean up", systemImageName: "scissors")
    }
}
