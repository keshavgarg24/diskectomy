import Foundation

/// How much the user would lose if this were gone for good.
public enum Importance: Int, Codable, Comparable, Sendable {
    case none = 0, low = 1, medium = 2, high = 3
    public static func < (a: Importance, b: Importance) -> Bool { a.rawValue < b.rawValue }
    public var title: String {
        switch self {
        case .none: "Disposable"
        case .low: "Low value"
        case .medium: "May matter to you"
        case .high: "Important"
        }
    }
}

/// Plain-language description of a piece of data.
public struct Explanation: Hashable, Sendable {
    public var title: String
    public var whatItIs: String
    public var whyItExists: String
    public var ifRemoved: String
    public var howToGetItBack: String
    public var removeWhen: String
    public var keepWhen: String
    public var importance: Importance
}

/// A hand-written guide to the places apps put data. It describes; it never decides what is safe.
public enum DataGuide {
    private struct Entry {
        let matches: (String) -> Bool
        let make: (_ owner: String, _ leaf: String) -> Explanation
    }

    private static func e(_ title: String, _ what: String, _ why: String, _ gone: String, _ back: String,
                          _ remove: String, _ keep: String, _ importance: Importance) -> Explanation {
        Explanation(title: title, whatItIs: what, whyItExists: why, ifRemoved: gone, howToGetItBack: back,
                    removeWhen: remove, keepWhen: keep, importance: importance)
    }

    private static func under(_ prefix: String) -> (String) -> Bool { { $0 == prefix || $0.hasPrefix(prefix + "/") } }
    private static func leafIs(_ names: Set<String>) -> (String) -> Bool { { names.contains(($0 as NSString).lastPathComponent) } }

    private static func packageStore(_ tool: String, _ language: String) -> (String, String) -> Explanation {
        { _, _ in e("\(tool) downloads", "Copies of \(language) packages that \(tool) has downloaded.",
                    "So the next install does not have to download them again.",
                    "Your projects keep working. The next install downloads again.",
                    "\(tool) downloads them again automatically.", "You need the space.", "You often work offline.", .none) }
    }

    // First match wins, so specific places come before general ones.
    private static let entries: [Entry] = [
        Entry(matches: under(".npm/_cacache"), make: packageStore("npm", "JavaScript")),
        Entry(matches: under("library/caches/homebrew"), make: packageStore("Homebrew", "command line")),
        Entry(matches: { $0.hasPrefix("library/caches/pip") || $0.hasPrefix(".cache/pip") || $0.hasPrefix(".cache/uv") }, make: packageStore("Python", "Python")),
        Entry(matches: { $0.hasPrefix("library/caches/yarn") || $0.hasPrefix(".cache/yarn") || $0.hasPrefix(".yarn/berry/cache") }, make: packageStore("Yarn", "JavaScript")),
        Entry(matches: { $0.hasPrefix("library/pnpm") || $0.contains("caches/pnpm") || $0.hasPrefix(".cache/pnpm") }, make: packageStore("pnpm", "JavaScript")),
        Entry(matches: under(".cargo"), make: packageStore("Cargo", "Rust")),
        Entry(matches: under(".gradle/caches"), make: packageStore("Gradle", "Java and Android")),
        Entry(matches: under(".bun/install/cache"), make: packageStore("Bun", "JavaScript")),
        Entry(matches: under("library/caches/cocoapods"), make: packageStore("CocoaPods", "iOS")),
        Entry(matches: under(".composer/cache"), make: packageStore("Composer", "PHP")),
        Entry(matches: under(".nuget/packages"), make: packageStore("NuGet", ".NET")),
        Entry(matches: under(".m2/repository"), make: { _, _ in e("Maven libraries", "Java libraries Maven downloaded, plus any you built and installed locally.", "Builds reuse them.", "The next build downloads again. Libraries you installed locally are not downloadable.", "Public libraries download again. Local ones must be rebuilt.", "You only use public libraries.", "You publish libraries into this folder yourself.", .medium) }),
        Entry(matches: under("library/developer/xcode/deriveddata"), make: { _, _ in e("Xcode build files", "Compiled code and search indexes for projects opened in Xcode.", "So rebuilding is fast.", "The next build and indexing are slower.", "Xcode creates them again.", "Builds behave strangely or you need space.", "You are in the middle of a big build.", .none) }),
        Entry(matches: under("library/developer/xcode/archives"), make: { _, _ in e("Shipped app archives", "Snapshots of apps you built for release, with the symbols that decode crash reports.", "Needed to resubmit a build or read its crashes.", "Crash reports for those versions stay unreadable.", "Cannot be rebuilt exactly.", "Those app versions are no longer in use.", "Any user still runs that version.", .high) }),
        Entry(matches: { $0.hasPrefix("library/developer/xcode/") && $0.contains("devicesupport") }, make: { _, _ in e("Device debugging files", "System symbols copied from an iPhone, iPad or Watch you connected to Xcode.", "So you can debug on that OS version.", "The first debug session with that device takes several minutes.", "Reconnect the device.", "You no longer test on that OS version.", "You still use a device on that version.", .low) }),
        Entry(matches: under("library/developer/coresimulator/caches"), make: { _, _ in e("Simulator cache", "Temporary files of the iOS Simulator.", "Faster simulator startup.", "One slower start.", "Rebuilt automatically.", "You need the space.", "A simulator is running.", .none) }),
        Entry(matches: under("library/android/sdk/system-images"), make: { _, _ in e("Android emulator system", "An Android version image used by the emulator.", "Virtual phones boot from it.", "Emulators using this version stop starting.", "Download again in Android Studio's SDK Manager.", "You no longer test that Android version.", "A virtual device still uses it.", .low) }),
        Entry(matches: under(".android/avd"), make: { _, _ in e("Android virtual device", "A virtual phone with its own apps and data.", "You test Android apps on it.", "That virtual phone and everything on it is gone.", "You can create a new one, but not its data.", "You do not use this virtual phone.", "It holds test data you need.", .medium) }),
        Entry(matches: { $0.hasPrefix(".ollama/models") || $0.hasPrefix(".lmstudio/models") || $0.hasPrefix(".cache/lm-studio") || $0.hasPrefix(".cache/huggingface") || $0.hasPrefix(".cache/torch") || $0.hasPrefix(".cache/whisper") }, make: { _, _ in e("Downloaded AI models", "Model files used by AI tools on your Mac. This folder can also hold your sign-in token.", "So models run without downloading each time.", "Models must be downloaded again. You may need to sign in again.", "Download again. Private or removed models may be gone.", "You stopped using those tools.", "You use them, or you trained or edited a model yourself.", .medium) }),
        Entry(matches: under("library/application support/mobilesync/backup"), make: { _, _ in e("iPhone or iPad backup", "A copy of a phone or tablet: messages, photos, app data and settings.", "To restore the device after loss or damage.", "You cannot restore from this date.", "Cannot be recreated.", "A newer backup exists and you do not need this date.", "It is the only copy of that device.", .high) }),
        Entry(matches: { $0.hasPrefix("library/itunes/") && $0.contains("software updates") }, make: { _, _ in e("Old device update file", "An iOS or iPadOS installer downloaded to update a device.", "Used once during the update.", "Nothing changes on your devices.", "Finder downloads it again if needed.", "The update is already installed.", "You are about to update without internet.", .none) }),
        Entry(matches: under("library/messages/attachments"), make: { _, _ in e("A file from Messages", "A photo, video or file someone sent you, or you sent, in Messages.", "So the conversation can show it.", "The message stays but the attachment shows as missing.", "With Messages in iCloud it can download again. Otherwise it cannot be recovered after the recovery period.", "You no longer need it and have a copy elsewhere or in iCloud.", "It is a memory you cannot get again.", .high) }),
        Entry(matches: { $0.contains("mail downloads") }, make: { _, _ in e("Opened email attachments", "Copies Mail made when you opened attachments.", "To show them in other apps.", "The originals stay in your emails.", "Open the attachment again.", "You have not edited these copies.", "You saved changes into one of these copies.", .low) }),
        Entry(matches: under("library/logs/diagnosticreports"), make: { _, _ in e("Crash reports", "Records of apps that crashed or froze.", "Developers use them to find the cause.", "Past crashes cannot be investigated.", "Cannot be recreated.", "Nothing is currently crashing.", "You are reporting a bug.", .medium) }),
        Entry(matches: under("library/logs"), make: { owner, _ in e("\(owner) activity logs", "Text records of what \(owner) did while running.", "For troubleshooting.", "Old history is gone. Nothing else changes.", "New logs are written as the app runs.", "Everything works normally.", "You are troubleshooting a problem.", .none) }),
        Entry(matches: { $0.hasPrefix("library/containers/") && $0.hasSuffix("library/caches") }, make: { owner, _ in e("\(owner) cache", "Temporary files kept by \(owner) inside its private folder.", "So it loads faster.", "Its next launch can be slower.", "The app rebuilds it.", "The app is closed.", "You rely on it offline.", .none) }),
        Entry(matches: leafIs(["cachestorage"]), make: { owner, _ in e("Offline website data", "Pages and files that websites saved inside \(owner).", "So some sites work without internet.", "Offline content is fetched again.", "Visit the site again while online.", "You are always online.", "You use web apps offline.", .low) }),
        Entry(matches: { under("library/caches")($0) || leafIs(["cache", "code cache", "gpucache", "dawncache", "shadercache", "grshadercache", "cacheddata", "dawnwebgpucache", "dawngraphitecache", "cachedextensionvsixs"])($0) }, make: { owner, _ in e("\(owner) cache", "Temporary copies of data \(owner) already has elsewhere, such as images, web pages or compiled code.", "So \(owner) opens and responds faster.", "\(owner) may be slower the first time afterwards. Your documents and sign-ins are normally not stored here.", "\(owner) rebuilds it as you use it.", "The app is closed and you need space, or it is misbehaving.", "You rely on it offline, for example downloaded music.", .none) }),
        Entry(matches: under(".cache"), make: { _, leaf in e("\(leaf) tool cache", "A folder a command line tool keeps for itself.", "Usually to avoid repeating downloads or work.", "The tool redoes that work. Some tools also keep sign-ins here.", "Usually rebuilt automatically.", "You know the tool and no longer use it.", "It holds a sign-in or hand-made files.", .medium) }),
        Entry(matches: under(".trash"), make: { _, _ in e("Item in your Trash", "Something already moved to the Trash.", "The Trash keeps it until you empty it.", "It leaves the Trash.", "Only from recovery or a backup.", "You meant to delete it.", "You are unsure what it is.", .low) }),
        Entry(matches: { ($0 as NSString).lastPathComponent == "node_modules" }, make: { _, _ in e("Project dependencies", "JavaScript libraries installed for one project.", "The project needs them to run.", "The project will not run until you install again.", "Run npm, yarn or pnpm install.", "You are not working on this project.", "You work on it now, offline, or edited a library by hand.", .low) }),
        Entry(matches: leafIs(["target", ".build", ".next", ".turbo"]), make: { _, _ in e("Project build output", "Files produced when a project was built.", "So the next build is faster.", "The next build starts from scratch.", "Build the project again.", "The project is idle.", "A build takes very long and you need it soon.", .low) }),
        Entry(matches: leafIs([".venv", "venv"]), make: { _, _ in e("Python environment", "The Python packages installed for one project.", "Keeps projects from interfering with each other.", "The project will not run until you recreate it.", "Create it again from requirements.txt or pyproject.toml.", "The project is idle.", "It has packages not listed in the project file.", .medium) }),
        Entry(matches: leafIs(["pods"]), make: { _, _ in e("iOS project libraries", "Libraries CocoaPods added to one app project.", "The app needs them to build.", "Builds fail until reinstalled.", "Run pod install.", "The project is idle.", "You edited a library by hand.", .low) }),
        Entry(matches: under("library/saved application state"), make: { owner, _ in e("\(owner) window memory", "Which windows and tabs \(owner) had open.", "So they reopen after a restart.", "The app starts with a fresh window.", "Saved again next time you quit it.", "The app reopens broken windows.", "You rely on windows coming back.", .low) }),
        Entry(matches: under("library/preferences"), make: { owner, _ in e("\(owner) settings", "Your choices and options for \(owner).", "So the app remembers how you set it up.", "The app returns to defaults.", "Set it up again by hand.", "The app is gone for good.", "You still use the app.", .medium) }),
        Entry(matches: under("library/launchagents"), make: { owner, _ in e("\(owner) background starter", "A small file that tells macOS to start something automatically.", "Updaters and helpers use it.", "That helper no longer starts by itself.", "Reinstalling the app adds it back.", "The app is already removed.", "You use the app.", .low) }),
        Entry(matches: under("library/application support"), make: { owner, _ in e("\(owner) data", "The working data of \(owner): databases, profiles, saved work and settings.", "The app cannot remember anything without it.", "You can lose accounts, history or work made in the app.", "Only if the app syncs it online.", "You uninstalled the app and do not want its data.", "You still use the app.", .high) }),
        Entry(matches: { under("library/containers")($0) || under("library/group containers")($0) }, make: { owner, _ in e("\(owner) private storage", "Everything \(owner) saves: settings, documents and caches.", "macOS keeps each sandboxed app's data separate.", "The app starts as if new and may lose documents.", "Only if the app syncs it online.", "You uninstalled the app and do not need its contents.", "You still use the app.", .high) }),
        Entry(matches: under("library/webkit"), make: { owner, _ in e("\(owner) web data", "Data from web pages shown inside the app.", "Keeps you signed in and remembers pages.", "You may need to sign in again.", "Created again as you use it.", "The app is gone.", "You want to stay signed in.", .medium) }),
        Entry(matches: under("library/httpstorages"), make: { owner, _ in e("\(owner) network memory", "Cookies and network details the app saved.", "Keeps sessions alive.", "You may need to sign in again.", "Created again.", "The app is gone.", "You want to stay signed in.", .low) }),
    ]

    private static let installers: Set<String> = ["dmg", "pkg", "xip", "iso", "mpkg"]
    private static let archives: Set<String> = ["zip", "gz", "tgz", "7z", "rar", "tar", "bz2", "xz"]

    /// `relativePath` is relative to the home folder.
    public static func explain(relativePath: String, owner: String?, isDirectory: Bool, measure: Measure? = nil) -> Explanation {
        let rel = relativePath.lowercased()
        let leaf = (relativePath as NSString).lastPathComponent
        let who = owner ?? readableOwner(leaf, in: rel)
        if let entry = entries.first(where: { $0.matches(rel) }) { return entry.make(who, leaf) }

        let ext = (leaf as NSString).pathExtension.lowercased()
        if installers.contains(ext) {
            return e("Installer file", "A disk image or package used to install software.", "Left behind after installing.", "The installed app is not affected.", "Download it again, if that version is still offered.", "The app is installed.", "It is an old or hard to find version.", .low)
        }
        if ["crdownload", "part", "download"].contains(ext) {
            return e("Unfinished download", "A download that did not complete.", "The browser keeps it so it can resume.", "You cannot resume it.", "Download it again.", "It stopped long ago.", "It is still downloading.", .none)
        }
        if rel.hasPrefix("applications/") || rel.hasSuffix(".app") {
            return e("\(leaf.replacingOccurrences(of: ".app", with: "")) app", "An application.", "You or an installer added it.", "You can no longer open it.", "Install it again.", "You no longer use it.", "You use it or paid for a copy you cannot re-download.", .medium)
        }
        if archives.contains(ext) {
            return e("Compressed archive", "Files packed into one.", "Usually downloaded or made to share.", "Its contents are gone unless you unpacked them.", "Only from where you got it.", "You already unpacked what you need.", "It is your only copy.", .medium)
        }
        let kind = measure?.kinds.first?.0
        let mostly = kind.map { " Most of it is \($0.lowercased())." } ?? ""
        let personal = rel.hasPrefix("documents/") || rel.hasPrefix("desktop/") || rel.hasPrefix("pictures/") || rel.hasPrefix("movies/") || rel.hasPrefix("music/") || rel.hasPrefix("downloads/")
        return e(isDirectory ? "Folder “\(leaf)”" : "File “\(leaf)”",
                 (personal ? "Something in your own folders." : "Diskectomy does not know this location.") + mostly,
                 personal ? "You, or an app acting for you, saved it there." : "An app or tool created it.",
                 "Unknown. It may be your only copy.", "Only from recovery or a backup.",
                 "You opened it and know you do not need it.", "You are not sure what it is.", personal ? .high : .medium)
    }

    /// Turns "com.vendor.AppName" or a folder name into something readable.
    static func readableOwner(_ leaf: String, in rel: String) -> String {
        let parts = rel.split(separator: "/").map(String.init)
        var name = leaf
        // Generic folder names say nothing, so use the folder that holds them.
        if ["cache", "caches", "code cache", "gpucache", "cachestorage", "data", "default", "shadercache", "cacheddata"].contains(leaf.lowercased()),
           let i = parts.firstIndex(where: { $0 == "application support" || $0 == "containers" }), i + 1 < parts.count {
            name = parts[i + 1]
        }
        for suffix in [".savedState", ".savedstate", ".plist", ".binarycookies"] where name.hasSuffix(suffix) { name = String(name.dropLast(suffix.count)) }
        if name.split(separator: ".").count >= 3, !name.contains(" ") { return AppLeftover(bundleID: name, items: []).displayName }
        return name.prefix(1).uppercased() + name.dropFirst()
    }
}
