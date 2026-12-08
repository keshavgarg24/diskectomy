import Foundation

/// Finds junk. Specific categories run first and claim their paths, so nothing is counted twice.
public struct JunkScanner {
    private let env: ScanEnvironment
    private let advisor: Advisor
    private let running: [RunningApp]
    private var claimed = Set<String>()
    private let processes: [String]

    public init(env: ScanEnvironment) {
        self.env = env
        self.advisor = Advisor(env: env)
        self.running = env.runningApps()
        self.processes = env.runningProcesses()
    }

    public mutating func scan(progress: ((String) -> Void)? = nil) -> [JunkCategory] {
        claimed = []
        let steps: [(String, (inout JunkScanner) -> JunkCategory?)] = [
            ("package caches", { $0.packageCaches() }),
            ("developer build data", { $0.xcode() }),
            ("tool caches", { $0.toolCaches() }),
            ("app caches", { $0.appCaches() }),
            ("sandboxed app caches", { $0.sandboxCaches() }),
            ("caches inside app data", { $0.embeddedCaches() }),
            ("logs", { $0.logs() }),
            ("Mail attachment copies", { $0.mailDownloads() }),
            ("Messages attachments", { $0.messageAttachments() }),
            ("installers", { $0.installers() }),
            ("device backups", { $0.deviceBackups() }),
            ("project folders", { $0.projectArtifacts() }),
            ("developer toolchains", { $0.toolchains() }),
            ("AI models", { $0.aiModels() }),
            ("duplicate downloads", { $0.duplicates() }),
            ("unpacked archives", { $0.unpackedArchives() }),
            ("old downloads", { $0.oldDownloads() }),
            ("screen captures", { $0.screenCaptures() }),
            ("Trash", { $0.trash() }),
        ]
        var out: [JunkCategory] = []
        for (label, step) in steps {
            progress?(label)
            if let category = step(&self), !category.items.isEmpty { out.append(category) }
        }
        return out.sorted { $0.size > $1.size }
    }

    // MARK: - helpers

    private func abs(_ rel: String) -> String { env.home + "/" + rel }

    private func children(_ rel: String, includeHidden: Bool = false) -> [(String, String)] {
        let dir = abs(rel)
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: dir) else { return [] }
        return names.filter { $0 != ".DS_Store" && $0 != ".localized" && (includeHidden || !$0.hasPrefix(".")) }
            .sorted().map { ($0, dir + "/" + $0) }
    }

    /// Something worth looking at. Claimed at once, judged later together with the rest of its category.
    private struct Candidate {
        let path: String, name: String?, mode: DeletionMode, known: KnownLocation?, owners: [String]
        let contentsOnly: Bool, minimum: Int64
    }

    private mutating func item(_ path: String, name: String? = nil, mode: DeletionMode, known: KnownLocation?,
                               owners: [String] = [], contentsOnly: Bool = false, minimum: Int64 = 0) -> Candidate? {
        guard !claimed.contains(path), FileManager.default.fileExists(atPath: path) else { return nil }
        claimed.insert(path)
        return Candidate(path: path, name: name, mode: mode, known: known, owners: owners, contentsOnly: contentsOnly, minimum: minimum)
    }

    private func evaluate(_ c: Candidate) -> JunkItem? {
        let measure = Measure.of(c.path)
        guard measure.size > c.minimum else { return nil }
        let url = URL(fileURLWithPath: c.path)
        // The newest file inside says more about age than the folder's own date.
        let modified = measure.newestChange
        let hints = c.owners.isEmpty ? [url.lastPathComponent] : c.owners
        let assessment = advisor.assess(url, known: c.known, ownerHints: hints, modified: modified, running: running, processes: processes)
        var found = JunkItem(name: c.name ?? url.lastPathComponent, url: url, size: measure.size, modified: modified, mode: c.mode,
                             contentsOnly: c.contentsOnly, ownerHints: hints, assessment: assessment)
        let facts = ItemFacts.gather(url, measure: measure, ownerHints: hints, env: env)
        var isDirectory: ObjCBool = false
        _ = FileManager.default.fileExists(atPath: c.path, isDirectory: &isDirectory)
        found.known = c.known
        found.facts = facts
        found.explanation = DataGuide.explain(relativePath: env.relative(c.path), owner: facts.ownerApp,
                                              isDirectory: isDirectory.boolValue, measure: measure)
        return found
    }

    private func category(_ id: String, _ name: String, _ symbol: String, _ explanation: String, _ candidates: [Candidate?]) -> JunkCategory {
        let list = candidates.compactMap { $0 }
        var results = [JunkItem?](repeating: nil, count: list.count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: list.count) { index in
            let found = evaluate(list[index])
            lock.lock(); results[index] = found; lock.unlock()
        }
        return JunkCategory(id: id, name: name, symbol: symbol, explanation: explanation,
                            items: results.compactMap { $0 }.sorted { $0.size > $1.size })
    }

    // MARK: - categories

    private mutating func packageCaches() -> JunkCategory {
        func store(_ tool: String) -> KnownLocation {
            KnownLocation(.remove, "\(tool) download cache. \(tool) fetches packages again when it needs them.",
                          consequence: "The next install downloads again.", trusted: true)
        }
        let stores: [(String, String)] = [
            ("Library/Caches/Homebrew", "Homebrew"), (".npm/_cacache", "npm"), ("Library/Caches/pip", "pip"),
            (".cache/pip", "pip"), (".cache/uv", "uv"), (".cache/yarn", "Yarn"), ("Library/Caches/Yarn", "Yarn"),
            ("Library/Caches/pnpm", "pnpm"), (".cache/pnpm", "pnpm"), (".cache/node", "Node.js"),
            (".bun/install/cache", "Bun"), (".cargo/registry/cache", "Cargo"), ("Library/Caches/CocoaPods", "CocoaPods"),
            ("Library/Caches/go-build", "Go"), (".cache/go-build", "Go"), (".cache/pre-commit", "pre-commit"),
            (".cache/deno", "Deno"),
        ]
        var items = stores.map { item(abs($0.0), name: "\($0.1)  (~/\($0.0))", mode: .permanent, known: store($0.1), owners: [$0.1]) }
        items.append(item(abs("Library/pnpm/store"), name: "pnpm store  (~/Library/pnpm/store)", mode: .permanent,
            known: KnownLocation(.review, "pnpm shares these files with your projects, so you may get back less space than shown.",
                                 consequence: "Projects keep working. New installs download again.", trusted: true)))
        items.append(item(abs(".gradle/caches"), name: "Gradle caches", mode: .permanent,
            known: KnownLocation(.review, "Gradle keeps every dependency version it has used.",
                                 consequence: "The next Android or Java build re-downloads them and can be slow.", trusted: true)))
        items.append(item(abs(".m2/repository"), name: "Maven repository", mode: .permanent,
            known: KnownLocation(.review, "Maven's downloaded libraries. Libraries you installed locally live here too.",
                                 consequence: "Downloads return on the next build. Locally installed ones do not.", trusted: true)))
        return category("packages", "Package downloads", "shippingbox",
                        "Copies of packages your developer tools downloaded.", items)
    }

    private mutating func xcode() -> JunkCategory {
        let derived = KnownLocation(.remove, "Xcode build output and indexes. Xcode makes them again.",
                                    consequence: "The next build and indexing take longer.", trusted: true)
        var items = children("Library/Developer/Xcode/DerivedData").map {
            item($0.1, mode: .permanent, known: derived, owners: ["com.apple.dt.Xcode"])
        }
        items += children("Library/Developer/CoreSimulator/Caches").map {
            item($0.1, name: "Simulator cache: \($0.0)", mode: .permanent, known: KnownLocation(.remove,
                "iOS Simulator cache. Your simulator devices and their apps stay.",
                consequence: "The simulator starts a little slower once.", trusted: true),
                owners: ["com.apple.iphonesimulator", "com.apple.dt.Xcode"])
        }
        for folder in ["iOS DeviceSupport", "watchOS DeviceSupport", "tvOS DeviceSupport"] {
            items += children("Library/Developer/Xcode/" + folder).map {
                item($0.1, name: "\(folder): \($0.0)", mode: .trash, known: KnownLocation(.review,
                    "Debug symbols for one OS version. Xcode copies them again when that device connects.",
                    consequence: "The first debug session with that device takes several minutes.", trusted: true),
                    owners: ["com.apple.dt.Xcode"])
            }
        }
        items += children("Library/Developer/Xcode/Archives").map {
            item($0.1, name: "Archives from \($0.0)", mode: .trash, known: KnownLocation(.review,
                "Builds you shipped. They hold the symbols needed to read their crash reports.",
                consequence: "These cannot be rebuilt exactly.", trusted: true), owners: ["com.apple.dt.Xcode"])
        }
        return category("xcode", "Xcode and Simulator", "hammer", "Build data, simulator caches and device symbols.", items)
    }

    private mutating func toolCaches() -> JunkCategory {
        let known: [String: KnownLocation] = [
            "huggingface": KnownLocation(.review, "Downloaded AI models, and possibly your Hugging Face login.",
                                         consequence: "Models download again, often many gigabytes."),
            "torch": KnownLocation(.review, "Downloaded PyTorch models and weights.", consequence: "Models download again."),
            "whisper": KnownLocation(.review, "Downloaded speech models.", consequence: "Models download again."),
            "puppeteer": KnownLocation(.review, "Browsers downloaded by Puppeteer.", consequence: "Reinstall before running tests.", trusted: true),
            "ms-playwright": KnownLocation(.review, "Browsers downloaded by Playwright.", consequence: "Reinstall before running tests.", trusted: true),
        ]
        // Every other folder in ~/.cache is judged on its own contents; the folder is never removed wholesale.
        var items = children(".cache", includeHidden: true).map { item($0.1, name: "~/.cache/\($0.0)", mode: .permanent, known: known[$0.0.lowercased()]) }
        items.append(item(abs("Library/Caches/ms-playwright"), name: "Playwright browsers", mode: .permanent, known: known["ms-playwright"]))
        return category("tool-caches", "Other tool caches", "wrench.and.screwdriver",
                        "Folders in ~/.cache, judged one by one because tools also keep models and logins there.", items)
    }

    private mutating func appCaches() -> JunkCategory {
        let items = children("Library/Caches").map { name, path -> Candidate? in
            let lower = name.lowercased()
            let known: KnownLocation
            if ["cloudkit", "com.apple.bird", "com.apple.icloudhelper"].contains(lower) {
                known = KnownLocation(.keep, "iCloud uses this to track syncing.", consequence: "Removing it can force a long re-sync.")
            } else if lower == "com.spotify.client" {
                known = KnownLocation(.review, "Spotify's cache. It can include music saved for offline listening.",
                                      consequence: "You may need to download offline music again.", trusted: true)
            } else if lower.hasPrefix("com.apple.") {
                known = KnownLocation(.review, "A cache that belongs to part of macOS.",
                                      consequence: "macOS rebuilds it. Some features are slow until it does.")
            } else {
                known = KnownLocation(.remove, "App cache. Apps rebuild these.", consequence: "The app may open more slowly once.")
            }
            return item(path, mode: .permanent, known: known)
        }
        return category("caches", "App caches", "internaldrive", "Temporary files apps keep so they load faster.", items)
    }

    private mutating func sandboxCaches() -> JunkCategory {
        let items = children("Library/Containers").map { name, path -> Candidate? in
            let caches = path + "/Data/Library/Caches"
            guard FileManager.default.fileExists(atPath: caches) else { return nil }
            let apple = name.lowercased().hasPrefix("com.apple.")
            return item(caches, name: name, mode: .permanent, known: KnownLocation(apple ? .review : .remove,
                apple ? "Cache of a sandboxed macOS app." : "Cache of a sandboxed app. The app rebuilds it.",
                consequence: "The app may open more slowly once."), owners: [name], contentsOnly: true)
        }
        return category("sandbox", "Sandboxed app caches", "square.dashed",
                        "App Store apps keep their caches in private containers.", items)
    }

    private static let embeddedNames: Set<String> = ["Cache", "Code Cache", "GPUCache", "DawnCache", "DawnWebGPUCache",
        "DawnGraphiteCache", "ShaderCache", "GrShaderCache", "CachedData", "CachedExtensionVSIXs"]

    /// Browsers and Electron apps hide large caches inside Application Support, where they show up as System Data.
    private mutating func embeddedCaches() -> JunkCategory {
        var found: [(String, [String])] = []
        func walk(_ path: String, trail: [String]) {
            guard trail.count < 5, let names = try? FileManager.default.contentsOfDirectory(atPath: path) else { return }
            for name in names {
                let full = path + "/" + name
                var st = stat()
                guard lstat(full, &st) == 0, st.st_mode & S_IFMT == S_IFDIR else { continue }
                if trail.isEmpty, name == "MobileSync" || name == "Diskectomy" || name.hasPrefix("com.apple.") { continue }
                let offline = name == "CacheStorage" && trail.last == "Service Worker"
                if !trail.isEmpty, Self.embeddedNames.contains(name) || offline { found.append((full, trail + [name])) }
                else { walk(full, trail: trail + [name]) }
            }
        }
        walk(abs("Library/Application Support"), trail: [])
        let items = found.map { path, trail -> Candidate? in
            let offline = trail.last == "CacheStorage"
            let known = offline
                ? KnownLocation(.review, "Data websites saved to work offline.", consequence: "Offline content in that app is fetched again.", trusted: true)
                // "Cache" is a name any app might use for anything, so its contents are still checked.
                : KnownLocation(.remove, "A cache kept inside the app's data folder. The app rebuilds it.", consequence: "The app may open more slowly once.", trusted: trail.last != "Cache")
            return item(path, name: trail.joined(separator: " / "), mode: .permanent, known: known, owners: Array(trail.dropLast()))
        }
        return category("embedded", "Caches hidden in app data", "eye.slash",
                        "Browser and desktop app caches stored outside the usual cache folder.", items)
    }

    private mutating func logs() -> JunkCategory {
        let items = children("Library/Logs").map { name, path -> Candidate? in
            let reports = name == "DiagnosticReports" || name == "CrashReporter"
            let known = reports
                ? KnownLocation(.keep, "Crash reports. Support teams need them to diagnose problems.", consequence: "Past crashes cannot be investigated.", trusted: true)
                : KnownLocation(.remove, "Activity logs written by an app.", consequence: "Old log history is gone.", trusted: true)
            return item(path, mode: .permanent, known: known)
        }
        return category("logs", "Logs", "doc.text", "Records apps write while they run.", items)
    }

    private mutating func mailDownloads() -> JunkCategory {
        let known = KnownLocation(.remove, "A copy Mail made when you opened an attachment. The original stays in the message.",
                                  consequence: "Mail makes a new copy next time.", trusted: true)
        let items = children("Library/Containers/com.apple.mail/Data/Library/Mail Downloads").map {
            item($0.1, mode: .permanent, known: known, owners: ["com.apple.mail"])
        }
        return category("mail", "Mail attachment copies", "paperclip", "Copies of attachments you opened.", items)
    }

    /// Photos, videos and files people sent in Messages. Always a decision for the user, never ticked.
    private mutating func messageAttachments() -> JunkCategory {
        let root = abs("Library/Messages/Attachments")
        let fm = FileManager.default
        var found: [(path: String, size: Int64)] = []
        for a in (try? fm.contentsOfDirectory(atPath: root)) ?? [] where a.count == 2 {
            for b in (try? fm.contentsOfDirectory(atPath: root + "/" + a)) ?? [] where b.count == 2 {
                for guid in (try? fm.contentsOfDirectory(atPath: root + "/\(a)/\(b)")) ?? [] {
                    let dir = root + "/\(a)/\(b)/\(guid)"
                    var total: Int64 = 0
                    var newest = Date.distantPast
                    for name in (try? fm.contentsOfDirectory(atPath: dir)) ?? [] {
                        var st = stat()
                        guard lstat(dir + "/" + name, &st) == 0, st.st_mode & S_IFMT == S_IFREG else { continue }
                        total += Int64(st.st_size)
                        newest = max(newest, Date(timeIntervalSince1970: TimeInterval(st.st_mtimespec.tv_sec)))
                    }
                    if total >= 5_000_000, env.now.timeIntervalSince(newest) > 90 * 86_400 { found.append((dir, total)) }
                }
            }
        }
        let known = KnownLocation(.review, "Something someone sent you in Messages, more than three months ago.",
            consequence: "The message stays, but the attachment shows as missing. With Messages in iCloud it can download again; otherwise this is the only copy.",
            trusted: true)
        let items = found.sorted { $0.size > $1.size }.prefix(300).map {
            item($0.path, mode: .trash, known: known, owners: ["com.apple.MobileSMS"])
        }
        return category("messages", "Messages attachments", "bubble.left.and.bubble.right",
                        "Large photos, videos and files from Messages. Look at each one first.", items)
    }

    private mutating func installers() -> JunkCategory {
        func squash(_ s: String) -> String { s.lowercased().filter { $0.isLetter } }
        let apps = env.installedAppNames.map(squash).filter { $0.count >= 4 }
        let items = children("Downloads").compactMap { name, path -> Candidate? in
            guard ContentProfile.installerExt.contains((name as NSString).pathExtension.lowercased()) else { return nil }
            let age = DirectorySize.modified(path).map { env.now.timeIntervalSince($0) / 86_400 } ?? 0
            let file = squash((name as NSString).deletingPathExtension)
            let installed = apps.first { file.hasPrefix($0) }
            let known = installed != nil && age > 14
                ? KnownLocation(.remove, "An installer older than two weeks for an app that is already installed.", consequence: "Download it again if you reinstall.", trusted: true)
                : KnownLocation(.review, "An installer. Check that you no longer need it.", consequence: "You may not be able to download this version again.", trusted: true)
            return item(path, mode: .trash, known: known)
        }
        return category("installers", "Installers in Downloads", "arrow.down.circle", "Disk images and packages left after installing.", items)
    }

    private struct Backup { let path: String; let device: String; let label: String; let date: Date? }

    /// The newest backup of every device is kept, so removing old ones never leaves a device without one.
    private mutating func deviceBackups() -> JunkCategory {
        let found: [Backup] = children("Library/Application Support/MobileSync/Backup").map { name, path in
            let info = NSDictionary(contentsOfFile: path + "/Info.plist")
            let device = (info?["Target Identifier"] as? String) ?? (info?["Unique Identifier"] as? String) ?? ""
            return Backup(path: path, device: device.uppercased(),
                          label: (info?["Device Name"] as? String) ?? name,
                          date: info?["Last Backup Date"] as? Date)
        }
        var newest: [String: Backup] = [:]
        for b in found where !b.device.isEmpty && b.date != nil {
            if let current = newest[b.device], current.date! >= b.date! { continue }
            newest[b.device] = b
        }
        let items = found.map { b -> Candidate? in
            let known: KnownLocation
            if b.device.isEmpty || b.date == nil {
                known = KnownLocation(.keep, "The backup's details cannot be read, so it is treated as your only copy.", consequence: "It cannot be recreated.", trusted: true)
            } else if newest[b.device]?.path == b.path {
                known = KnownLocation(.keep, "The newest backup of this device.", consequence: "You would have no local backup of it.", trusted: true)
            } else {
                known = KnownLocation(.review, "An older backup. A newer one exists for the same device.", consequence: "You cannot restore to this earlier date.", trusted: true)
            }
            let when = b.date.map { $0.formatted(date: .abbreviated, time: .omitted) } ?? "unknown date"
            return item(b.path, name: "\(b.label), \(when)", mode: .trash, known: known, owners: ["backup"])
        }
        return category("backups", "iPhone and iPad backups", "iphone", "Backups made by Finder.", items)
    }

    private static let projectRoots = ["Documents", "Desktop", "Developer", "Projects", "projects", "Code", "code", "dev", "src", "repos", "workspace", "Sites"]

    /// Dependency and build folders inside your own projects. Never selected automatically.
    private mutating func projectArtifacts() -> JunkCategory {
        let fm = FileManager.default
        var items: [Candidate?] = []
        var visited = 0
        var seenRoots = Set<String>()
        func walk(_ dir: String, depth: Int) {
            guard depth <= 6, visited < 20_000, let names = try? fm.contentsOfDirectory(atPath: dir) else { return }
            visited += 1
            let set = Set(names)
            for name in names {
                let full = dir + "/" + name
                var st = stat()
                guard lstat(full, &st) == 0, st.st_mode & S_IFMT == S_IFDIR else { continue }
                let manifest: String?
                switch name {
                case "node_modules": manifest = ["package.json"].first(where: set.contains)
                case "target": manifest = ["Cargo.toml", "pom.xml"].first(where: set.contains)
                case ".next", ".turbo": manifest = ["package.json"].first(where: set.contains)
                case ".venv", "venv": manifest = ["requirements.txt", "pyproject.toml", "Pipfile"].first(where: set.contains)
                case "Pods": manifest = ["Podfile"].first(where: set.contains)
                case ".build": manifest = ["Package.swift"].first(where: set.contains)
                default:
                    if !name.hasPrefix("."), !name.hasSuffix(".app"), !name.hasSuffix("library") { walk(full, depth: depth + 1) }
                    continue
                }
                // Without the file that describes how to rebuild it, a folder with this name is left alone.
                guard let manifest else { continue }
                let idle = DirectorySize.modified(dir + "/" + manifest).map { Int(env.now.timeIntervalSince($0) / 86_400) }
                let project = (dir as NSString).lastPathComponent
                let age = idle.map { " \(manifest) last changed \(Format.plural($0, "day")) ago." } ?? ""
                items.append(item(full, name: "\(project) / \(name)", mode: .permanent, known: KnownLocation(.review,
                    "Rebuildable from \(manifest) in this project.\(age)",
                    consequence: "Install or build again before working on the project.", trusted: true), owners: ["project"],
                    minimum: 5_000_000))
            }
        }
        for root in Self.projectRoots {
            let path = abs(root)
            let real = PathGuard.canonical(path).lowercased()
            if seenRoots.insert(real).inserted { walk(path, depth: 1) }
        }
        return category("projects", "Project build folders", "folder.badge.gearshape",
                        "Dependencies and build output in your own projects.", items)
    }

    private mutating func toolchains() -> JunkCategory {
        func review(_ why: String, _ consequence: String) -> KnownLocation {
            KnownLocation(.review, why, consequence: consequence, trusted: true)
        }
        var items: [Candidate?] = []
        for folder in ["iPhone Software Updates", "iPad Software Updates", "iPod Software Updates"] {
            items += children("Library/iTunes/" + folder).map { item($0.1, mode: .trash, known:
                KnownLocation(.remove, "A device update installer that has done its job.", consequence: "Finder downloads it again if needed.", trusted: true), owners: ["update"]) }
        }
        items += children("Library/Android/sdk/system-images").map { item($0.1, name: "Android images: \($0.0)", mode: .trash,
            known: review("Android emulator system images.", "Emulators using them stop starting until downloaded again."), owners: ["com.google.android.studio"]) }
        items += children(".android/avd").filter { $0.0.hasSuffix(".avd") }.map { item($0.1, name: "Virtual device: \($0.0)", mode: .trash,
            known: review("A virtual Android phone and its data.", "Its apps and data are lost."), owners: ["com.google.android.studio"]) }
        for (rel, label) in [(".composer/cache", "Composer cache"), (".yarn/berry/cache", "Yarn cache"), (".nuget/packages", "NuGet packages"),
                             ("go/pkg/mod", "Go modules"), (".pub-cache", "Dart and Flutter packages"),
                             ("Library/Developer/Xcode/UserData/Previews", "Xcode preview data")] {
            items.append(item(abs(rel), name: label, mode: .trash, known: review("Files a developer tool downloaded or generated.", "The next build or install makes them again."), owners: [label]))
        }
        items += children("Library/Saved Application State").filter { !$0.0.hasPrefix("com.apple.") }.map {
            item($0.1, mode: .trash, known: review("Remembers which windows an app had open.", "The app opens with a fresh window."),
                 owners: [$0.0.replacingOccurrences(of: ".savedState", with: "")], minimum: 1_000_000) }
        return category("toolchains", "Developer and system extras", "cpu", "Emulators, update files and other things that pile up.", items)
    }

    private mutating func aiModels() -> JunkCategory {
        let known = KnownLocation(.review, "AI models downloaded to this Mac. They are often many gigabytes.", consequence: "They must be downloaded again.", trusted: true)
        let items = [".ollama/models", ".lmstudio/models"].map { item(abs($0), name: "~/\($0)", mode: .trash, known: known, owners: [String($0.dropFirst().prefix { $0 != "/" })]) }
        return category("ai-models", "AI models", "brain", "Large model files used by local AI apps.", items)
    }

    private func downloadFiles() -> [(String, String, Int64, Date)] {
        children("Downloads").compactMap { name, path in
            var st = stat()
            guard lstat(path, &st) == 0, st.st_mode & S_IFMT == S_IFREG else { return nil }
            return (name, path, Int64(st.st_size), Date(timeIntervalSince1970: TimeInterval(st.st_mtimespec.tv_sec)))
        }
    }

    private mutating func oldDownloads() -> JunkCategory {
        let items = downloadFiles().compactMap { name, path, size, modified -> Candidate? in
            let days = env.now.timeIntervalSince(modified) / 86_400
            let unfinished = ["crdownload", "part"].contains((name as NSString).pathExtension.lowercased())
            guard (unfinished && days > 7) || (days > 180 && size > 20_000_000) else { return nil }
            return item(path, mode: .trash, known: KnownLocation(.review,
                unfinished ? "A download that never finished." : "A large download not changed for over six months.",
                consequence: "You may not be able to download it again.", trusted: true), owners: ["download"])
        }
        return category("old-downloads", "Old downloads", "tray.full", "Forgotten files in Downloads. Check each one.", items)
    }

    /// Byte-for-byte copies in Downloads. The oldest of each set is never offered.
    private mutating func duplicates() -> JunkCategory {
        let bySize = Dictionary(grouping: downloadFiles().filter { $0.2 > 1_000_000 }, by: \.2).filter { $0.value.count > 1 }
        var items: [Candidate?] = []
        for group in bySize.values {
            let byHash = Dictionary(grouping: group) { FileHash.sha256($0.1) ?? $0.1 }
            for same in byHash.values where same.count > 1 {
                let ordered = same.sorted { ($0.3, $0.0.count) < ($1.3, $1.0.count) }
                claimed.insert(ordered[0].1)
                items += ordered.dropFirst().map { item($0.1, mode: .trash, known: KnownLocation(.review,
                    "An exact copy of “\(ordered[0].0)”.", consequence: "Keep at least one of the two.", trusted: true), owners: ["download"]) }
            }
        }
        return category("duplicates", "Duplicate downloads", "doc.on.doc", "Identical files saved more than once.", items)
    }

    private static let archiveExt: Set<String> = ["zip", "tar", "gz", "tgz", "7z", "rar", "xz", "bz2"]

    /// An archive with a folder of the same name beside it has very likely been opened already.
    private mutating func unpackedArchives() -> JunkCategory {
        let items = downloadFiles().compactMap { name, path, size, _ -> Candidate? in
            guard size > 5_000_000, Self.archiveExt.contains((name as NSString).pathExtension.lowercased()) else { return nil }
            var base = (name as NSString).deletingPathExtension
            if base.hasSuffix(".tar") { base = (base as NSString).deletingPathExtension }
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: abs("Downloads/" + base), isDirectory: &isDirectory), isDirectory.boolValue else { return nil }
            return item(path, mode: .trash, known: KnownLocation(.review,
                "An archive with an unpacked folder named “\(base)” beside it.",
                consequence: "Check the folder is complete first. The archive itself is not kept.", trusted: true), owners: ["download"])
        }
        return category("archives", "Archives already unpacked", "archivebox", "Zip files that appear to have been opened.", items)
    }

    private mutating func screenCaptures() -> JunkCategory {
        let items = children("Desktop").compactMap { name, path -> Candidate? in
            guard name.hasPrefix("Screen Recording") || name.hasPrefix("Screenshot") || name.hasPrefix("Screen Shot"),
                  let modified = DirectorySize.modified(path), env.now.timeIntervalSince(modified) > 90 * 86_400 else { return nil }
            return item(path, mode: .trash, known: KnownLocation(.review, "A screen capture older than three months.",
                consequence: "It is your only copy unless you saved it elsewhere.", trusted: true), owners: ["capture"])
        }
        return category("captures", "Old screen captures", "camera.viewfinder", "Screenshots and recordings left on the Desktop.", items)
    }

    private mutating func trash() -> JunkCategory {
        let known = KnownLocation(.review, "Already in the Trash. Removing it now is permanent.", consequence: "Unless it is kept for recovery, it cannot be brought back.", trusted: true)
        let items = children(".Trash", includeHidden: true).map { item($0.1, mode: .permanent, known: known, owners: ["trash"]) }
        return category("trash", "Trash", "trash", "Never selected for you, because emptying it cannot be undone.", items)
    }
}
