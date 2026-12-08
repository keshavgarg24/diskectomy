import AppKit
import DiskectomyCore
import SwiftUI

enum Pane: String, CaseIterable, Identifiable {
    case overview, map, reports, clean, large, photos, apps, snapshots, recovery, history, settings
    var id: String { rawValue }
    var title: String {
        switch self {
        case .overview: "Overview"
        case .map: "Storage map"
        case .reports: "Reports"
        case .clean: "Clean up"
        case .large: "Large files"
        case .photos: "Similar photos"
        case .apps: "Apps"
        case .snapshots: "Snapshots"
        case .recovery: "Recovery"
        case .history: "History"
        case .settings: "Settings"
        }
    }
    var symbol: String {
        switch self {
        case .overview: "waveform.path.ecg"
        case .map: "chart.pie.fill"
        case .reports: "chart.bar.fill"
        case .clean: "scissors"
        case .large: "doc.fill"
        case .photos: "photo.on.rectangle.angled"
        case .apps: "square.grid.2x2.fill"
        case .snapshots: "clock.arrow.circlepath"
        case .recovery: "arrow.uturn.backward.circle"
        case .history: "list.bullet.rectangle"
        case .settings: "gearshape.fill"
        }
    }
}

enum ScanTarget: Equatable {
    case home, disk, folder(URL)
    var path: String {
        switch self {
        case .home: NSHomeDirectory()
        case .disk: "/"
        case .folder(let u): u.path
        }
    }
    var title: String {
        switch self {
        case .home: "Home"
        case .disk: "Whole disk"
        case .folder(let u): u.lastPathComponent
        }
    }
}

/// A removal waiting for the user's consent.
struct RemovalPlan: Identifiable {
    let id = UUID()
    let origin: String
    var requests: [RemovalRequest]
    /// Verdicts by path, so the consent sheet can warn about items that are not plainly safe.
    var verdicts: [String: Assessment]
}

@MainActor
final class AppModel: ObservableObject {
    @Published var pane: Pane = .overview

    // Disk scan
    @Published var root: FileNode?
    @Published var report = StorageReport()
    @Published var target: ScanTarget = .home
    @Published var isScanning = false
    @Published var scanWasStopped = false
    @Published var progress = BulkScanner.Progress()
    @Published var scanSeconds: TimeInterval = 0

    // Junk analysis
    @Published var junk: [JunkCategory] = []
    @Published var isAnalyzing = false
    @Published var analyzingStep = ""
    @Published var hasAnalyzed = false
    @Published var apps: [InstalledApp] = []
    @Published var leftovers: [AppLeftover] = []
    @Published var snapshots: [LocalSnapshot] = []
    @Published var systemSpace: [SystemSpaceItem] = []

    // Removal
    @Published var collector = Collector()
    @Published var plan: RemovalPlan?
    @Published var removingName: String?
    @Published var result: CleanSession?
    @Published var message: String?

    @Published var volume = VolumeInfo.current()
    @Published var hasFullDiskAccess = FullDiskAccess.check()
    @Published var history = HistoryData()
    @Published var insights = Insights()
    @Published var inspecting: JunkItem?

    // Menu bar and background checks
    @Published var menuBarEnabled: Bool = UserDefaults.standard.object(forKey: "menuBarEnabled") as? Bool ?? true {
        didSet { UserDefaults.standard.set(menuBarEnabled, forKey: "menuBarEnabled") }
    }
    @Published var dailyCheck: Bool = UserDefaults.standard.object(forKey: "dailyCheck") as? Bool ?? true {
        didSet { UserDefaults.standard.set(dailyCheck, forKey: "dailyCheck") }
    }
    /// Tell me when this much can be cleaned. Zero turns the notice off.
    @Published var notifyGB: Int = UserDefaults.standard.object(forKey: "notifyGB") as? Int ?? 0 {
        didSet { UserDefaults.standard.set(notifyGB, forKey: "notifyGB"); if notifyGB > 0 { Notifier.requestAuthorization() } }
    }
    /// Show the result on the user's other Apple devices without an app there: a Reminders item, and a status file in
    /// iCloud Drive that Shortcuts can read.
    @Published var remindOnDevices: Bool = UserDefaults.standard.bool(forKey: "remindOnDevices") {
        didSet { UserDefaults.standard.set(remindOnDevices, forKey: "remindOnDevices") }
    }
    @Published var shareStatus: Bool = UserDefaults.standard.bool(forKey: "shareStatus") {
        didSet { UserDefaults.standard.set(shareStatus, forKey: "shareStatus"); if shareStatus { publishStatus() } }
    }
    @Published var lastChecked: Date? = UserDefaults.standard.object(forKey: "lastChecked") as? Date
    @Published var launchAtLogin = LoginItem.isOn

    func setLaunchAtLogin(_ on: Bool) {
        if let problem = LoginItem.set(on) { message = problem }
        launchAtLogin = LoginItem.isOn
    }

    /// Runs every few minutes while the app is open, including when only the menu bar item is showing.
    private func backgroundTick() {
        refreshDisk()
        guard dailyCheck, !isAnalyzing, !isScanning, !ProcessInfo.processInfo.isLowPowerModeEnabled,
              ProcessInfo.processInfo.thermalState.rawValue < ProcessInfo.ThermalState.serious.rawValue,
              lastChecked.map({ Date().timeIntervalSince($0) > 86_400 }) ?? true else { return }
        analyze()
    }

    private func publishStatus() {
        guard shareStatus else { return }
        let volume = self.volume, check = LastCheck.saved
        Task.detached { if let problem = CloudStatus.write(volume: volume, check: check) { await MainActor.run { self.message = "Status could not be shared: \(problem)" } } }
    }

    private func announceIfWorthIt() {
        LastCheck.saved = LastCheck(categories: junk)
        publishStatus()
        let safe = insights.safeBytes
        let threshold = Int64(notifyGB > 0 ? notifyGB : 5) * 1_000_000_000
        guard safe >= threshold, notifyGB > 0 || remindOnDevices else { return }
        let last = UserDefaults.standard.object(forKey: "lastNotified") as? Date
        guard last.map({ Date().timeIntervalSince($0) > 7 * 86_400 }) ?? true else { return }
        UserDefaults.standard.set(Date(), forKey: "lastNotified")
        let title = "\(Format.bytes(safe)) can be cleaned on your Mac"
        let body = "Diskectomy found safe items. Open it to review them. Nothing is removed until you say so."
        if notifyGB > 0 { Notifier.post(title: title, body: body) }
        if remindOnDevices { Task { if let problem = await ReminderBridge.post(title: title, notes: body) { message = problem } } }
    }

    /// Acts on a request from Siri or a link: opens the screen it names.
    func handle(url: URL) {
        switch url.host?.lowercased() {
        case "scan": startScan(.home)
        case "check": pane = .overview; analyze()
        case "clean": pane = .clean
        case "map": pane = .map
        case "recovery": pane = .recovery
        case "photos": pane = .photos
        default: break
        }
    }

    private func applyPendingPane() {
        guard let name = UserDefaults.standard.string(forKey: "pendingPane") else { return }
        UserDefaults.standard.removeObject(forKey: "pendingPane")
        if let target = Pane(rawValue: name) { pane = target }
    }

    // On-device assistant
    let assistantReady = OnDeviceAssistant.isAvailable
    @Published var assistantAnswer: String?
    @Published var assistantBusy = false

    func ask(_ question: String) {
        let text = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !assistantBusy else { return }
        assistantBusy = true
        assistantAnswer = nil
        let facts = OnDeviceAssistant.facts(volume: volume, categories: junk, held: held, kept: kept.count)
        Task {
            do { assistantAnswer = try await OnDeviceAssistant.answer(text, facts: facts) }
            catch { assistantAnswer = error.localizedDescription }
            assistantBusy = false
        }
    }

    // Similar photos
    @Published var photoGroups: [SimilarGroup] = []
    @Published var photoStatus: String?
    @Published var findingPhotos = false
    @Published var photosChecked = false

    func findSimilarPhotos() {
        guard !findingPhotos else { return }
        findingPhotos = true
        photoStatus = "Looking for pictures"
        let env = environment()
        Task {
            let groups = await Task.detached(priority: .userInitiated) {
                PhotoFinder(env: env).find { step in Task { @MainActor in self.photoStatus = step } }
            }.value
            photoGroups = groups
            photosChecked = true
            findingPhotos = false
            photoStatus = nil
        }
    }

    // Recovery
    @Published var held: [HeldItem] = []
    @Published var keepDays: Int = UserDefaults.standard.object(forKey: "keepDays") as? Int ?? Vault.defaultDays {
        didSet { UserDefaults.standard.set(keepDays, forKey: "keepDays") }
    }

    @Published var vaultPolicy: VaultPolicy = VaultPolicy(rawValue: UserDefaults.standard.string(forKey: "vaultPolicy") ?? "") ?? .smart {
        didSet { UserDefaults.standard.set(vaultPolicy.rawValue, forKey: "vaultPolicy") }
    }

    /// Paths the user never wants suggested for removal.
    @Published private(set) var kept: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "keptPaths") ?? [])

    // Updates
    private var skippedVersion: String? = UserDefaults.standard.string(forKey: "skippedVersion")
    @Published var update: AvailableUpdate?
    @Published var isUpdating = false
    @Published var updateStatus = ""
    @Published var checksForUpdates: Bool = UserDefaults.standard.object(forKey: "checksForUpdates") as? Bool ?? true {
        didSet { UserDefaults.standard.set(checksForUpdates, forKey: "checksForUpdates") }
    }
    private let vault: Vault
    private var housekeeping: Timer?
    private var backgroundTimer: Timer?

    private let store: HistoryStore
    private var scanner: BulkScanner?
    private let home: String
    private var activation: NSObjectProtocol?

    init() {
        var home = NSHomeDirectory()
        var historyDirectory = HistoryStore.defaultDirectory
        #if DEBUG
        // Development only: run against a throwaway home folder so screenshots and trials touch no real data.
        if let fake = ProcessInfo.processInfo.environment["DISKECTOMY_HOME"] {
            home = fake
            historyDirectory = URL(fileURLWithPath: fake + "/Library/Application Support/Diskectomy")
        }
        #endif
        self.home = home
        store = HistoryStore(directory: historyDirectory)
        vault = Vault(directory: historyDirectory.appendingPathComponent("Recovery"))
        history = store.data
        message = store.problem
        activation = NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshDisk(); self?.applyPendingPane() }
        }
        expireHeld()
        housekeeping = Timer.scheduledTimer(withTimeInterval: 3_600, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.expireHeld()
                self?.checkForUpdates()
            }
        }
        checkForUpdates()
        backgroundTimer = Timer.scheduledTimer(withTimeInterval: 600, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.backgroundTick() }
        }
        Task { try? await Task.sleep(nanoseconds: 20_000_000_000); self.backgroundTick() }
        #if DEBUG
        DevCapture.startIfRequested(self)
        #endif
    }

    // MARK: - recovery

    func refreshHeld() { held = vault.items() }

    private func expireHeld() {
        let vault = vault
        Task {
            held = await Task.detached { vault.purgeExpired(); return vault.items() }.value
            refreshDisk()
        }
    }

    func restore(_ items: [HeldItem]) {
        guard removingName == nil else { return }
        removingName = "Restoring"
        let vault = vault, wall = environment().guardWall
        Task {
            let problems = await Task.detached {
                items.compactMap { item -> String? in
                    do { try vault.restore(item, guardWall: wall); return nil }
                    catch { return "\(item.name): \(error.localizedDescription)" }
                }
            }.value
            removingName = nil
            refreshHeld()
            refreshDisk()
            if !problems.isEmpty { message = problems.joined(separator: "\n") }
            analyze()
        }
    }

    func purge(_ ids: Set<UUID>) {
        guard removingName == nil else { return }
        removingName = "Deleting for good"
        let vault = vault
        Task {
            let problem = await Task.detached { () -> String? in
                do { try vault.purge(ids); return nil } catch { return error.localizedDescription }
            }.value
            removingName = nil
            refreshHeld()
            refreshDisk()
            message = problem
        }
    }

    /// Frees the space of what the last operation set aside.
    func purge(session: CleanSession) {
        let paths = Set(session.entries.filter { $0.mode == .held }.map(\.path))
        purge(Set(vault.items().filter { item in
            item.removedAt >= session.date.addingTimeInterval(-1)
                && paths.contains { item.originalPath == $0 || item.originalPath.hasPrefix($0 + "/") }
        }.map(\.id)))
    }

    func setKept(_ on: Bool, path: String) {
        if on { kept.insert(path) } else { kept.remove(path) }
        UserDefaults.standard.set(kept.sorted(), forKey: "keptPaths")
        // Anything the choice covers is unticked at once, without waiting for another check.
        if on {
            for c in junk.indices {
                for i in junk[c].items.indices where junk[c].items[i].id == path || junk[c].items[i].id.hasPrefix(path + "/") {
                    junk[c].items[i].selected = false
                }
            }
            collector.remove(path)
        }
        analyze()
    }

    // MARK: - updates

    func skipUpdate(_ version: String) {
        skippedVersion = version
        UserDefaults.standard.set(version, forKey: "skippedVersion")
        update = nil
        updateStatus = ""
    }

    private var publicKey: String { Bundle.main.infoDictionary?["DKUpdatePublicKey"] as? String ?? "" }
    private var lastUpdateCheck: Date?

    func checkForUpdates(manual: Bool = false) {
        if !manual {
            guard checksForUpdates, lastUpdateCheck.map({ Date().timeIntervalSince($0) > 86_000 }) ?? true else { return }
        }
        lastUpdateCheck = Date()
        if manual { updateStatus = "Checking…" }
        Task {
            do {
                let found = try await Updater.check(current: Brand.version)
                // A skipped version stays quiet until a newer one exists or the user asks.
                update = manual || found?.version != skippedVersion ? found : nil
                if manual { updateStatus = update.map { "Version \($0.version) is available." } ?? "You have the newest version." }
            } catch {
                if manual { updateStatus = "Could not check. Are you online?" }
            }
        }
    }

    func canInstall(_ update: AvailableUpdate) -> Bool { !publicKey.isEmpty && update.zip != nil && update.signature != nil }

    func installUpdate(_ update: AvailableUpdate) {
        guard canInstall(update) else { NSWorkspace.shared.open(update.page); return }
        guard removingName == nil, !isUpdating else { return }
        isUpdating = true
        let app = Bundle.main.bundleURL, id = Bundle.main.bundleIdentifier ?? "", key = publicKey
        Task {
            do {
                try await Task.detached { try await Updater.install(update, over: app, bundleID: id, publicKey: key) }.value
                let relaunch = NSWorkspace.OpenConfiguration()
                relaunch.createsNewApplicationInstance = true
                NSWorkspace.shared.openApplication(at: app, configuration: relaunch) { _, _ in
                    Task { @MainActor in NSApp.terminate(nil) }
                }
            } catch {
                isUpdating = false
                message = error.localizedDescription
            }
        }
    }

    private func environment() -> ScanEnvironment {
        var env = ScanEnvironment(home: home, installedAppNames: apps.map(\.name),
                                  apps: apps.map { KnownApp(name: $0.name, bundleID: $0.bundleID, path: $0.url.path) })
        env.kept = kept
        return env
    }

    func refreshDisk() {
        volume = VolumeInfo.current()
        hasFullDiskAccess = FullDiskAccess.check()
    }

    var historyFile: URL { store.file }
    var historyCSV: String { store.csv() }
    func clearHistory() { store.clear(); history = store.data }

    // MARK: - disk scan

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true; panel.canChooseFiles = false
        panel.prompt = "Scan"
        if panel.runModal() == .OK, let url = panel.url { startScan(.folder(url)) }
    }

    func startScan(_ target: ScanTarget) {
        guard !isScanning else { return }
        self.target = target
        isScanning = true
        scanWasStopped = false
        progress = .init()
        let scanner = BulkScanner()
        self.scanner = scanner
        let path = target == .home ? home : target.path
        let started = Date()
        Task {
            let ticker = Task {
                while !Task.isCancelled {
                    progress = scanner.progress
                    try? await Task.sleep(nanoseconds: 120_000_000)
                }
            }
            let (tree, built) = await Task.detached(priority: .userInitiated) {
                let tree = scanner.scan(path: path)
                return (tree, StorageReport.build(tree))
            }.value
            ticker.cancel()
            progress = scanner.progress
            root = tree
            report = built
            scanSeconds = Date().timeIntervalSince(started)
            scanWasStopped = scanner.isCanceled
            isScanning = false
            refreshDisk()
            // A stopped scan has partial totals, so it stays out of the history.
            if !scanWasStopped {
                store.add(ScanRecord(date: Date(), target: target.title, bytes: tree.size, files: tree.fileCount, diskUsed: volume.used))
                history = store.data
            }
        }
    }

    func cancelScan() { scanner?.cancel() }

    // MARK: - junk

    func analyze() {
        guard !isAnalyzing else { return }
        isAnalyzing = true
        let home = home
        let report: @Sendable (String) -> Void = { step in Task { @MainActor in self.analyzingStep = step } }
        Task {
            report("installed apps")
            let apps = await Task.detached { AppInventory(env: ScanEnvironment(home: home)).installedApps() }.value
            self.apps = apps
            let env = environment()
            let (junk, leftovers, snapshots, system) = await Task.detached(priority: .userInitiated) {
                var scanner = JunkScanner(env: env)
                let junk = scanner.scan { report($0) }
                report("app leftovers")
                let leftovers = AppInventory(env: env).leftovers(installed: apps)
                report("snapshots and system space")
                return (junk, leftovers, LocalSnapshot.list(), SystemSpaceItem.survey(home: env.home))
            }.value
            self.junk = junk
            insights = Insights.build(junk)
            self.leftovers = leftovers
            self.snapshots = snapshots
            self.systemSpace = system
            hasAnalyzed = true
            isAnalyzing = false
            lastChecked = Date()
            UserDefaults.standard.set(lastChecked, forKey: "lastChecked")
            refreshDisk()
            announceIfWorthIt()
        }
    }

    /// Opens the full description of anything, using what the last check already knows when it can.
    func inspect(_ url: URL) {
        if let known = allJunk.first(where: { $0.id == url.path }) { inspecting = known; return }
        let env = environment()
        Task {
            let found: JunkItem = await Task.detached(priority: .userInitiated) { Inspector.inspect(url, env: env) }.value
            inspecting = found
        }
    }

    var allJunk: [JunkItem] { junk.flatMap(\.items) }
    var selectedJunk: Int64 { junk.reduce(0) { $0 + $1.selectedSize } }
    func junkBytes(_ verdict: Verdict) -> Int64 { junk.reduce(0) { $0 + $1.size(of: verdict) } }

    func setSelected(_ on: Bool, category: String, item: String? = nil) {
        guard let c = junk.firstIndex(where: { $0.id == category }) else { return }
        for i in junk[c].items.indices where junk[c].items[i].selectable && (item == nil || junk[c].items[i].id == item) {
            junk[c].items[i].selected = on
        }
    }

    func selectOnlySafe() {
        for c in junk.indices {
            for i in junk[c].items.indices {
                junk[c].items[i].selected = junk[c].items[i].assessment.verdict == .remove && junk[c].items[i].selectable
            }
        }
    }

    func planCleanup() {
        var requests: [RemovalRequest] = [], verdicts: [String: Assessment] = [:]
        for category in junk {
            for item in category.items where item.selected && item.selectable {
                requests.append(RemovalRequest(item, category: category.name))
                verdicts[item.id] = item.assessment
            }
        }
        if !requests.isEmpty { plan = RemovalPlan(origin: "Clean up", requests: requests, verdicts: verdicts) }
    }

    // MARK: - tray (collector)

    /// Judges any file or folder, wherever it was dragged from.
    func addToTray(_ urls: [URL]) {
        let env = environment()
        let known = Dictionary(allJunk.map { ($0.id, $0.assessment) }, uniquingKeysWith: { a, _ in a })
        Task {
            let items = await Task.detached(priority: .userInitiated) {
                urls.compactMap { url -> CollectorItem? in
                    var isDirectory: ObjCBool = false
                    guard url.isFileURL, FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else { return nil }
                    let assessment = known[url.path] ?? Advisor(env: env).assess(url, known: nil, modified: DirectorySize.modified(url.path))
                    return CollectorItem(url: url, size: DirectorySize.of(url.path), isDirectory: isDirectory.boolValue, assessment: assessment)
                }
            }.value
            for item in items {
                if case .rejected(let why) = collector.add(item) { message = "“\(item.name)” can’t be removed. \(why)" }
            }
        }
    }

    func trashTray() {
        planTrash(origin: "Removal tray", items: collector.items.map { ($0.url, $0.size, $0.assessment) })
    }

    /// Anything picked by hand goes to the Trash, never straight to deletion.
    func planTrash(origin: String, items: [(URL, Int64, Assessment?)]) {
        let env = environment()
        let requests = items.map { url, size, _ in
            RemovalRequest(name: url.lastPathComponent, url: url, size: size, mode: .trash, category: origin, requiresOwnerClosed: false)
        }
        var verdicts: [String: Assessment] = [:]
        for (url, _, known) in items {
            verdicts[url.path] = known ?? Advisor(env: env).assess(url, known: nil, modified: DirectorySize.modified(url.path))
        }
        if !requests.isEmpty { plan = RemovalPlan(origin: origin, requests: requests, verdicts: verdicts) }
    }

    // MARK: - removal

    func perform(_ plan: RemovalPlan, keepDays: Int) {
        self.plan = nil
        guard removingName == nil else { return }
        removingName = "Preparing"
        let env = environment()
        let before = volume.available
        let vault = vault, policy = vaultPolicy
        // Taken before the work starts, so everything it holds is dated after this.
        let started = Date()
        Task {
            let outcomes = await Task.detached(priority: .userInitiated) {
                Remover(env: env, vault: vault, keepDays: keepDays, policy: policy).remove(plan.requests) { _, name in Task { @MainActor in self.removingName = name } }
            }.value
            refreshDisk()
            let session = CleanSession(date: started, origin: plan.origin, outcomes: outcomes, freeBefore: before, freeAfter: volume.available)
            store.add(session)
            history = store.data
            if let problem = store.problem { message = problem }
            for outcome in outcomes where outcome.status == .removed { collector.remove(outcome.request.url.path) }
            removingName = nil
            refreshHeld()
            result = session
            analyze()
            if root != nil { startScan(target) }
        }
    }

    // MARK: - snapshots

    func removeSnapshots(_ one: LocalSnapshot?) {
        guard removingName == nil else { return }
        removingName = "Waiting for the administrator password"
        let count = one == nil ? snapshots.filter { $0.stamp != nil }.count : 1
        Task {
            let error = await Task.detached { one.map(LocalSnapshot.delete) ?? LocalSnapshot.thinAll() }.value
            let list = await Task.detached { LocalSnapshot.list() }.value
            let removed = snapshots.filter { old in old.stamp != nil && !list.contains(old) }
            let before = volume.available
            snapshots = list
            removingName = nil
            refreshDisk()
            if let error, error != "Canceled" { message = error }
            if error == nil, count > 0, !removed.isEmpty {
                var session = CleanSession(date: Date(), origin: "Snapshots", outcomes: [], freeBefore: before, freeAfter: volume.available)
                // macOS does not report snapshot sizes, so their bytes are recorded as unknown (zero).
                session.entries = removed.map { HistoryEntry(name: $0.id, path: "Local snapshot", category: "Snapshots", bytes: 0, mode: .permanent, status: .removed, message: "Size not reported by macOS") }
                store.add(session)
                history = store.data
            }
        }
    }
}
